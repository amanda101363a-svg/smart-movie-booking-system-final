
namespace MovieBookingWeb.Models
{
    public class BookingSuccessViewModel
    {
        // 訂單資訊
        public int BookingID { get; set; }
        public string BookingCode { get; set; } = "";
        public string Status { get; set; } = "";
        public decimal TotalAmount { get; set; }
        public string PaymentMethod { get; set; } = "";

        // 電影及場次資訊
        public string MovieTitle { get; set; } = "";
        public string CinemaName { get; set; } = "";
        public string CinemaAddress { get; set; } = "";
        public string TheaterName { get; set; } = "";
        public DateTime StartTime { get; set; }

        // 購買的票券
        public List<BookingTicketItem> Tickets { get; set; }
            = new List<BookingTicketItem>();
    }

    public class BookingTicketItem
    {
        public int BookingSeatID { get; set; }
        public string TicketStatus { get; set; } = "";
        public string RowLabel { get; set; } = "";
        public int SeatNumber { get; set; }
        public string TicketTypeName { get; set; } = "";
        public decimal Price { get; set; }
    }
}
