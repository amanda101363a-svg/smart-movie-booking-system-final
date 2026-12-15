namespace MovieBookingWeb.Models
{
    public class AssistantViewModel
    {
        public string Question { get; set; } = "";
        public string? Answer { get; set; }
        public string? Error { get; set; }
        public List<(int MovieID, string Title)> Movies { get; set; } = new();
    }
}
