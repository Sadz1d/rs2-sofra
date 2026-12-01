namespace Sofra.API.Requests.Recommender;

/// <summary>Paginacija preporuka (Page, PageSize do 100). Pretraga i sortiranje ne vrijede: redoslijed određuje score.</summary>
public class RecommendationListRequest : PagedRequest;
