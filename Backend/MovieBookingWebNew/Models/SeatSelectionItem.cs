
namespace MovieBookingWeb.Models
{
    public class SeatSelectionItem
    {
        public int SeatID { get; set; }

        public string RowLabel { get; set; } = "";

        public int SeatNumber { get; set; }

        public string Status { get; set; } = "";

        // Standard 或 Wheelchair
        public string SeatType { get; set; } = "";

        // 這個座位右邊是走道
        public bool AisleAfter { get; set; }

        // 判斷座位是否可以選擇
        public bool IsAvailable
        {
            get { return Status == "Available"; }
        }
    }
}
