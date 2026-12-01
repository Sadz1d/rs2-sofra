using System.Linq.Expressions;
using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Sofra.API.Data;
using Sofra.API.DTOs;
using Sofra.API.DTOs.News;
using Sofra.API.Entities;
using Sofra.API.Exceptions;
using Sofra.API.Requests.News;
using Sofra.API.Services.Interfaces;
using Sofra.Shared.Events;

namespace Sofra.API.Services;

public class NewsService(AppDbContext dbContext, IImageUploadService imageUploadService, IEventPublisher eventPublisher) : INewsService
{
    private static readonly Expression<Func<News, NewsResponse>> ProjectToResponse = x => new NewsResponse(
        x.Id, x.Title, x.Text, x.ImageUrl,
        x.PublishAt, x.ExpiresAt, x.IsPublished, x.SendPush,
        x.CreatedById, x.CreatedBy.FirstName + " " + x.CreatedBy.LastName);

    public async Task<PagedResult<NewsResponse>> GetListAsync(NewsListRequest request, bool isStaff, CancellationToken cancellationToken = default)
    {
        var query = dbContext.News.AsNoTracking().AsQueryable();

        if (isStaff)
        {
            if (request.IsPublished.HasValue)
            {
                query = query.Where(x => x.IsPublished == request.IsPublished);
            }
        }
        else
        {
            // Gost/mobilni klijent nikad ne vidi nacrte, zakazane (PublishAt u buducnosti) ni istekle obavijesti.
            var now = DateTime.UtcNow;
            query = query.Where(x => x.IsPublished && x.PublishAt <= now && (x.ExpiresAt == null || x.ExpiresAt > now));
        }

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            query = query.Where(x => x.Title.Contains(request.Search) || x.Text.Contains(request.Search));
        }

        query = request.SortDesc ? query.OrderBy(x => x.PublishAt) : query.OrderByDescending(x => x.PublishAt);

        return await query.Select(ProjectToResponse).ToPagedResultAsync(request, cancellationToken);
    }

    public async Task<NewsResponse> GetByIdAsync(int id, bool isStaff, CancellationToken cancellationToken = default)
    {
        var entity = await dbContext.News.AsNoTracking().Where(x => x.Id == id).Select(ProjectToResponse).FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException($"Obavijest sa Id {id} ne postoji.");

        if (!isStaff)
        {
            var now = DateTime.UtcNow;
            var visible = entity.IsPublished && entity.PublishAt <= now && (entity.ExpiresAt == null || entity.ExpiresAt > now);
            if (!visible)
            {
                throw new NotFoundException($"Obavijest sa Id {id} ne postoji.");
            }
        }

        return entity;
    }

    public async Task<NewsResponse> CreateAsync(NewsRequest request, int actorUserId, CancellationToken cancellationToken = default)
    {
        var entity = new News
        {
            Title = request.Title,
            Text = request.Text,
            PublishAt = request.PublishAt,
            ExpiresAt = request.ExpiresAt,
            IsPublished = request.IsPublished,
            SendPush = request.SendPush,
            CreatedById = actorUserId,
        };

        var sendPush = MarkPushSentIfDue(entity);

        dbContext.News.Add(entity);
        await dbContext.SaveChangesAsync(cancellationToken);

        if (sendPush)
        {
            await PublishPushAsync(entity, cancellationToken);
        }

        return await GetByIdAsync(entity.Id, isStaff: true, cancellationToken);
    }

    public async Task<NewsResponse> UpdateAsync(int id, NewsRequest request, CancellationToken cancellationToken = default)
    {
        var entity = await dbContext.News.FirstOrDefaultAsync(x => x.Id == id, cancellationToken)
            ?? throw new NotFoundException($"Obavijest sa Id {id} ne postoji.");

        entity.Title = request.Title;
        entity.Text = request.Text;
        entity.PublishAt = request.PublishAt;
        entity.ExpiresAt = request.ExpiresAt;
        entity.IsPublished = request.IsPublished;
        entity.SendPush = request.SendPush;

        var sendPush = MarkPushSentIfDue(entity);

        await dbContext.SaveChangesAsync(cancellationToken);

        if (sendPush)
        {
            await PublishPushAsync(entity, cancellationToken);
        }

        return await GetByIdAsync(id, isStaff: true, cancellationToken);
    }

    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var entity = await dbContext.News.FirstOrDefaultAsync(x => x.Id == id, cancellationToken)
            ?? throw new NotFoundException($"Obavijest sa Id {id} ne postoji.");

        imageUploadService.DeleteIfExists(entity.ImageUrl);

        dbContext.News.Remove(entity);
        await dbContext.SaveChangesAsync(cancellationToken);
    }

    public async Task NotifyDueAsync(CancellationToken cancellationToken = default)
    {
        var now = DateTime.UtcNow;
        var due = await dbContext.News
            .Where(x => x.IsPublished && x.SendPush && x.PushSentAt == null && x.PublishAt <= now && (x.ExpiresAt == null || x.ExpiresAt > now))
            .ToListAsync(cancellationToken);

        foreach (var news in due)
        {
            news.PushSentAt = now;
        }

        if (due.Count == 0)
        {
            return;
        }

        await dbContext.SaveChangesAsync(cancellationToken);

        foreach (var news in due)
        {
            await PublishPushAsync(news, cancellationToken);
        }
    }

    /// <summary>
    /// Obavijest koja je objavljena, ima SendPush i jos nije obavijestila goste a vec je vidljiva (termin objave je stigao,
    /// nije istekla) dobija oznaku PushSentAt - oznaka ide u isti upis kao i obavijest, pa se notifikacija ne salje dvaput
    /// kad se obavijest kasnije mijenja. Vraca true kad treba objaviti dogadjaj (poslije uspjesnog upisa).
    /// </summary>
    private static bool MarkPushSentIfDue(News entity)
    {
        var now = DateTime.UtcNow;
        var due = entity.IsPublished && entity.SendPush && entity.PushSentAt is null
            && entity.PublishAt <= now && (entity.ExpiresAt is null || entity.ExpiresAt > now);
        if (due)
        {
            entity.PushSentAt = now;
        }

        return due;
    }

    private Task PublishPushAsync(News entity, CancellationToken cancellationToken) =>
        eventPublisher.PublishAsync(
            new NewsPublishedEvent(Guid.NewGuid(), DateTime.UtcNow, entity.Id, entity.Title),
            EventRoutingKeys.NewsPublished,
            cancellationToken);

    public async Task<NewsResponse> SetImageAsync(int id, IFormFile file, CancellationToken cancellationToken = default)
    {
        var entity = await dbContext.News.FirstOrDefaultAsync(x => x.Id == id, cancellationToken)
            ?? throw new NotFoundException($"Obavijest sa Id {id} ne postoji.");

        var newUrl = await imageUploadService.SaveAsync(file, "news", cancellationToken);
        imageUploadService.DeleteIfExists(entity.ImageUrl);
        entity.ImageUrl = newUrl;

        await dbContext.SaveChangesAsync(cancellationToken);

        return await GetByIdAsync(id, isStaff: true, cancellationToken);
    }
}
