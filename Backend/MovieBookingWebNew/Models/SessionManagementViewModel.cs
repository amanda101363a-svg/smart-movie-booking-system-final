
namespace MovieBookingWeb.Models
{
    public class SessionManagementViewModel
    {
        // 場次編號
        public int SessionID { get; set; }

        // 電影編號
        public int MovieID { get; set; }

        // 電影名稱
        public string MovieTitle { get; set; } = "";

        // 影廳編號
        public int TheaterID { get; set; }

        // 影廳名稱
        public string TheaterName { get; set; } = "";

        // 影城名稱
        public string CinemaName { get; set; } = "";

        // 開演時間
        public DateTime StartTime { get; set; }

        // 基本票價
        public decimal TicketBasePrice { get; set; }

        // 這個場次已經有幾筆訂單（有訂單就不能修改或刪除）
        public int BookingCount { get; set; }

        // 是否啟用
        public bool IsActive { get; set; }
    }
}
