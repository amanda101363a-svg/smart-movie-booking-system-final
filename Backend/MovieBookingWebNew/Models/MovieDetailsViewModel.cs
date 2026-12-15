
namespace MovieBookingWeb.Models
{
    public class MovieDetailsViewModel
    {
        // 電影基本資料
        public Movie Movie { get; set; } = new Movie();

        // 電影的所有放映場次
        public List<MovieSession> MovieSessions { get; set; }
            = new List<MovieSession>();
    }
}
