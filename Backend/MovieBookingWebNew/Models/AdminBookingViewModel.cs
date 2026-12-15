
namespace MovieBookingWeb.Models
{
    public class AdminBookingViewModel
    {
        public int BookingID { get; set; }

        public string BookingCode { get; set; } = "";

        public int MemberID { get; set; }

        public string MemberName { get; set; } = "";

        public string MemberEmail { get; set; } = "";

        public string MovieTitle { get; set; } = "";

        public DateTime StartTime { get; set; }

        public decimal TotalAmount { get; set; }

        public string Status { get; set; } = "";

        public DateTime CreatedAt { get; set; }
    }
}
