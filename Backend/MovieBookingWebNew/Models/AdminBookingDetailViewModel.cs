
namespace MovieBookingWeb.Models
{
    public class AdminBookingDetailViewModel
    {
        // 訂單基本資料
        public int BookingID { get; set; }
        public string BookingCode { get; set; } = "";
        public string MemberName { get; set; } = "";
        public string MemberEmail { get; set; } = "";

        // 電影與場次資料
        public string MovieTitle { get; set; } = "";
        public DateTime StartTime { get; set; }

        // 單張電影票資料
        public int BookingSeatID { get; set; }
        public string TicketNumber { get; set; } = "";
        public string SeatName { get; set; } = "";
        public string TicketTypeName { get; set; } = "";
        public decimal Price { get; set; }
        public string TicketStatus { get; set; } = "";
    }
}
