namespace MovieBookingWeb.Models
{
    public class BookingListItem
    {
        public int BookingID { get; set; }

        public string BookingCode { get; set; } = "";

        public string MovieTitle { get; set; } = "";

        public string CinemaName { get; set; } = "";

        public string TheaterName { get; set; } = "";

        public DateTime StartTime { get; set; }

        public DateTime BookingDate { get; set; }

        public decimal TotalAmount { get; set; }

        public string Status { get; set; } = "";
    }
}