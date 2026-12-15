
using System.ComponentModel.DataAnnotations;

namespace MovieBookingWeb.Models
{
    public class CreateSessionViewModel
    {
        // 電影編號
        [Required]
        public int MovieID { get; set; }

        // 影城編號
        [Required]
        public int CinemaID { get; set; }

        // 影廳編號
        [Required]
        public int TheaterID { get; set; }

        // 開演時間
        [Required]
        public DateTime StartTime { get; set; }

        // 基本票價
        [Required]
        [Range(1, 10000, ErrorMessage = "票價必須介於 1 到 10000 元")]
        public decimal TicketBasePrice { get; set; }
    }
}
