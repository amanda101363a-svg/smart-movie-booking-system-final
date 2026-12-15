
namespace MovieBookingWeb.Models
{
    public class Movie
    {
        public int MovieID { get; set; }

        public string Title { get; set; } = "";

        public string Rating { get; set; } = "";

        public string Description { get; set; } = "";

        public int Duration { get; set; }

        public DateTime ReleaseDate { get; set; }

        public string PosterURL { get; set; } = "";

        public bool IsPublished { get; set; }

        public DateTime CreatedAt { get; set; }
    }
}
