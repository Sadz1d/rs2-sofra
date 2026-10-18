using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Sofra.API.Data;
using Sofra.API.DTOs.Payments;
using Sofra.API.Entities;
using Sofra.API.Enums;
using Sofra.API.Exceptions;
using Sofra.API.Options;
using Sofra.API.Requests.Payments;
using Sofra.API.Services.Interfaces;
using Sofra.Shared.Events;
using Stripe;

namespace Sofra.API.Services;

public class PaymentService(
    AppDbContext dbContext,
    IEventPublisher eventPublisher,
    IOptions<StripeOptions> stripeOptions) : IPaymentService
{
    private readonly StripeOptions _stripeOptions = stripeOptions.Value;

    public async Task<PaymentIntentResponse> CreateIntentAsync(PaymentIntentRequest request, int actorUserId, bool isStaff, CancellationToken cancellationToken = default)
    {
        var order = await dbContext.Orders.Include(x => x.Payment).FirstOrDefaultAsync(x => x.Id == request.OrderId, cancellationToken)
            ?? throw new NotFoundException($"Narudžba sa Id {request.OrderId} ne postoji.");

        if (!isStaff && order.UserId != actorUserId)
        {
            throw new ForbiddenException("Ne možete platiti tuđu narudžbu.");
        }

        if (order.Status == OrderStatus.Cancelled)
        {
            throw new BusinessException("Otkazana narudžba se ne može platiti.");
        }

        if (order.Payment is { Status: PaymentStatus.Succeeded or PaymentStatus.Refunded })
        {
            throw new BusinessException("Narudžba je već plaćena.");
        }

        if (order.Payment is not null)
        {
            return await RetryIntentAsync(order, order.Payment, cancellationToken);
        }

        var cardMethodId = await dbContext.PaymentMethods.Where(x => x.Code == "CARD").Select(x => x.Id).FirstOrDefaultAsync(cancellationToken);
        if (cardMethodId == 0)
        {
            throw new BusinessException("Način plaćanja 'Kartica' nije podešen u šifarniku.");
        }

        var intent = await CreateStripeIntentAsync(order, cancellationToken);

        var payment = new Payment
        {
            CreatedAt = DateTime.UtcNow,
            OrderId = order.Id,
            PaymentMethodId = cardMethodId,
            Amount = order.Total,
            Status = PaymentStatus.Pending,
            StripePaymentIntentId = intent.Id,
        };

        dbContext.Payments.Add(payment);
        await dbContext.SaveChangesAsync(cancellationToken);

        return new PaymentIntentResponse(payment.Id, intent.ClientSecret, order.Total, _stripeOptions.Currency);
    }

    public async Task HandleWebhookAsync(string json, string signature, CancellationToken cancellationToken = default)
    {
        Event stripeEvent;
        try
        {
            // throwOnApiVersionMismatch: false - Stripe nalog moze biti na drugoj API verziji od
            // one koju SDK ocekuje; validni webhook ne smije biti odbijen samo zbog te razlike.
            stripeEvent = EventUtility.ConstructEvent(json, signature, _stripeOptions.WebhookSecret, throwOnApiVersionMismatch: false);
        }
        catch (StripeException)
        {
            throw new BusinessException("Nevažeći Stripe potpis.");
        }

        if (await dbContext.ProcessedStripeEvents.AnyAsync(x => x.StripeEventId == stripeEvent.Id, cancellationToken))
        {
            // Idempotentno - isti Stripe event je vec obradjen, ne mijenjaj stanje ponovo.
            return;
        }

        Payment? succeededPayment = null;

        if (stripeEvent.Type == EventTypes.PaymentIntentSucceeded && stripeEvent.Data.Object is PaymentIntent succeededIntent)
        {
            var payment = await dbContext.Payments.Include(x => x.Order).ThenInclude(x => x.User)
                .FirstOrDefaultAsync(x => x.StripePaymentIntentId == succeededIntent.Id, cancellationToken);

            if (payment is not null && payment.Status != PaymentStatus.Succeeded)
            {
                payment.Status = PaymentStatus.Succeeded;
                payment.PaidAt = DateTime.UtcNow;
                succeededPayment = payment;
            }
        }
        else if (stripeEvent.Type == EventTypes.PaymentIntentPaymentFailed && stripeEvent.Data.Object is PaymentIntent failedIntent)
        {
            var payment = await dbContext.Payments.FirstOrDefaultAsync(x => x.StripePaymentIntentId == failedIntent.Id, cancellationToken);
            if (payment is not null)
            {
                payment.Status = PaymentStatus.Failed;
            }
        }

        dbContext.ProcessedStripeEvents.Add(new ProcessedStripeEvent { StripeEventId = stripeEvent.Id, ProcessedAt = DateTime.UtcNow });
        await dbContext.SaveChangesAsync(cancellationToken);

        if (succeededPayment is not null)
        {
            // Objavljivanje ide tek nakon uspjesnog SaveChangesAsync, nikad unutar transakcije.
            await eventPublisher.PublishAsync(
                new PaymentSucceededEvent(
                    Guid.NewGuid(), DateTime.UtcNow,
                    succeededPayment.Id, succeededPayment.OrderId, succeededPayment.Order.Number,
                    succeededPayment.Order.UserId, succeededPayment.Order.User.Email ?? string.Empty,
                    $"{succeededPayment.Order.User.FirstName} {succeededPayment.Order.User.LastName}",
                    succeededPayment.Amount),
                EventRoutingKeys.PaymentSucceeded,
                cancellationToken);
        }
    }

    public async Task<PaymentResponse> CreateCashPaymentAsync(CashPaymentRequest request, CancellationToken cancellationToken = default)
    {
        var order = await dbContext.Orders.Include(x => x.Payment).FirstOrDefaultAsync(x => x.Id == request.OrderId, cancellationToken)
            ?? throw new NotFoundException($"Narudžba sa Id {request.OrderId} ne postoji.");

        if (order.Payment is { Status: PaymentStatus.Succeeded or PaymentStatus.Refunded })
        {
            throw new BusinessException("Narudžba već ima plaćanje.");
        }

        var cashMethod = await dbContext.PaymentMethods.FirstOrDefaultAsync(x => x.Code == "CASH", cancellationToken)
            ?? throw new BusinessException("Način plaćanja 'Gotovina' nije podešen u šifarniku.");

        if (order.Payment is { } openCardPayment)
        {
            // Gost je probao karticu (neuspjelo ili napusteno), pa placa gotovinom: isti zapis postaje gotovinski.
            await ReleaseCardIntentAsync(openCardPayment, cancellationToken);
            openCardPayment.PaymentMethodId = cashMethod.Id;
            openCardPayment.StripePaymentIntentId = null;
            openCardPayment.Amount = order.Total;
            openCardPayment.Status = PaymentStatus.Succeeded;
            openCardPayment.PaidAt = DateTime.UtcNow;
            await dbContext.SaveChangesAsync(cancellationToken);

            return ToResponse(openCardPayment, order.Number, cashMethod.Name);
        }

        var payment = new Payment
        {
            CreatedAt = DateTime.UtcNow,
            OrderId = order.Id,
            PaymentMethodId = cashMethod.Id,
            Amount = order.Total,
            Status = PaymentStatus.Succeeded,
            PaidAt = DateTime.UtcNow,
        };

        dbContext.Payments.Add(payment);
        await dbContext.SaveChangesAsync(cancellationToken);

        return ToResponse(payment, order.Number, cashMethod.Name);
    }

    public async Task<PaymentResponse> RefundAsync(int paymentId, RefundRequest request, CancellationToken cancellationToken = default)
    {
        var payment = await dbContext.Payments.Include(x => x.Order).Include(x => x.PaymentMethod).FirstOrDefaultAsync(x => x.Id == paymentId, cancellationToken)
            ?? throw new NotFoundException($"Plaćanje sa Id {paymentId} ne postoji.");

        if (payment.Status is not (PaymentStatus.Succeeded or PaymentStatus.Refunded))
        {
            throw new BusinessException($"Plaćanje u statusu '{payment.Status}' se ne može refundirati.");
        }

        var alreadyRefunded = payment.RefundedAmount ?? 0;
        var remaining = payment.Amount - alreadyRefunded;
        var refundAmount = request.Amount ?? remaining;

        if (refundAmount <= 0)
        {
            throw new BusinessException("Iznos povrata mora biti veći od 0.");
        }

        if (refundAmount > remaining)
        {
            throw new BusinessException($"Iznos povrata ({refundAmount:0.00}) premašuje preostali plaćeni iznos ({remaining:0.00}).");
        }

        if (payment.PaymentMethod.Code == "CARD")
        {
            if (string.IsNullOrWhiteSpace(payment.StripePaymentIntentId))
            {
                throw new BusinessException("Kartično plaćanje nema Stripe PaymentIntent Id.");
            }

            Refund refund;
            try
            {
                var refundService = new RefundService();
                refund = await refundService.CreateAsync(new RefundCreateOptions
                {
                    PaymentIntent = payment.StripePaymentIntentId,
                    Amount = ToStripeAmount(refundAmount),
                }, cancellationToken: cancellationToken);
            }
            catch (StripeException ex)
            {
                throw new BusinessException($"Stripe povrat nije uspio: {ex.StripeError?.Message ?? ex.Message}");
            }

            payment.StripeRefundId = refund.Id;
        }

        payment.RefundedAmount = alreadyRefunded + refundAmount;
        payment.RefundedAt = DateTime.UtcNow;
        payment.Status = PaymentStatus.Refunded;

        await dbContext.SaveChangesAsync(cancellationToken);

        return ToResponse(payment, payment.Order.Number, payment.PaymentMethod.Name);
    }

    /// <summary>
    /// Ponovni pokusaj kartice za narudzbu ciji je raniji pokusaj neuspjesan (Failed) ili napusten (Pending).
    /// Ako je stari PaymentIntent jos upotrebljiv, vraca se isti (Stripe ga nakon odbijene kartice vraca u
    /// requires_payment_method), pa nikad ne nastaju dva otvorena intenta za istu narudzbu; ako je placanje vec
    /// u obradi ili uspjelo, novi pokusaj se odbija da ne dodje do duplog placanja.
    /// </summary>
    private async Task<PaymentIntentResponse> RetryIntentAsync(Order order, Payment payment, CancellationToken cancellationToken)
    {
        PaymentIntent? previous = null;
        if (!string.IsNullOrEmpty(payment.StripePaymentIntentId))
        {
            try
            {
                previous = await new PaymentIntentService().GetAsync(payment.StripePaymentIntentId, cancellationToken: cancellationToken);
            }
            catch (StripeException ex)
            {
                throw new BusinessException($"Provjera Stripe plaćanja nije uspjela: {ex.StripeError?.Message ?? ex.Message}");
            }
        }

        if (previous?.Status is "succeeded" or "processing")
        {
            throw new BusinessException("Plaćanje ove narudžbe je već u obradi. Sačekajte potvrdu.");
        }

        var reusable = previous?.Status is "requires_payment_method" or "requires_confirmation" or "requires_action";
        var intent = reusable ? previous! : await CreateStripeIntentAsync(order, cancellationToken);

        payment.StripePaymentIntentId = intent.Id;
        payment.Status = PaymentStatus.Pending;
        await dbContext.SaveChangesAsync(cancellationToken);

        return new PaymentIntentResponse(payment.Id, intent.ClientSecret, order.Total, _stripeOptions.Currency);
    }

    private async Task<PaymentIntent> CreateStripeIntentAsync(Order order, CancellationToken cancellationToken)
    {
        try
        {
            return await new PaymentIntentService().CreateAsync(new PaymentIntentCreateOptions
            {
                // Iznos se uvijek racuna na serveru iz narudzbe - klijent ga nikad ne salje.
                Amount = ToStripeAmount(order.Total),
                Currency = _stripeOptions.Currency,
                Metadata = new Dictionary<string, string>
                {
                    ["orderId"] = order.Id.ToString(),
                    ["orderNumber"] = order.Number,
                },
            }, cancellationToken: cancellationToken);
        }
        catch (StripeException ex)
        {
            throw new BusinessException($"Kreiranje Stripe plaćanja nije uspjelo: {ex.StripeError?.Message ?? ex.Message}");
        }
    }

    /// <summary>Ponistava otvoreni (neplaceni) PaymentIntent da se kasnije ne bi mogao naplatiti uz gotovinu.</summary>
    private async Task ReleaseCardIntentAsync(Payment payment, CancellationToken cancellationToken)
    {
        if (string.IsNullOrEmpty(payment.StripePaymentIntentId))
        {
            return;
        }

        try
        {
            var intentService = new PaymentIntentService();
            var intent = await intentService.GetAsync(payment.StripePaymentIntentId, cancellationToken: cancellationToken);
            if (intent.Status is "succeeded" or "processing")
            {
                throw new BusinessException("Kartično plaćanje ove narudžbe je u obradi ili završeno, pa se gotovina ne može evidentirati.");
            }

            if (intent.Status != "canceled")
            {
                await intentService.CancelAsync(intent.Id, cancellationToken: cancellationToken);
            }
        }
        catch (StripeException ex)
        {
            throw new BusinessException($"Poništavanje otvorenog kartičnog plaćanja nije uspjelo: {ex.StripeError?.Message ?? ex.Message}");
        }
    }

    private static long ToStripeAmount(decimal amount) => (long)Math.Round(amount * 100, MidpointRounding.AwayFromZero);

    private static PaymentResponse ToResponse(Payment payment, string orderNumber, string paymentMethodName) => new(
        payment.Id, payment.OrderId, orderNumber,
        payment.PaymentMethodId, paymentMethodName,
        payment.Amount, payment.Status,
        payment.StripePaymentIntentId,
        payment.RefundedAmount, payment.StripeRefundId,
        payment.PaidAt, payment.RefundedAt, payment.CreatedAt);
}
