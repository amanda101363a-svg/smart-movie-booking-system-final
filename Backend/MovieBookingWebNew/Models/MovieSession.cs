
namespace MovieBookingWeb.Models
{
    public class MovieSession
    {
        public int SessionID { get; set; }

        public int MovieID { get; set; }

        public int TheaterID { get; set; }

        public DateTime StartTime { get; set; }

        public decimal TicketBasePrice { get; set; }

        public string CinemaName { get; set; } = "";

        public string CinemaAddress { get; set; } = "";

        public string TheaterName { get; set; } = "";

        public string Region { get; set; } = "";

        public string HallType { get; set; } = "";
    }
}
