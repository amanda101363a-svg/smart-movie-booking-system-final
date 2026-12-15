
using System.ComponentModel.DataAnnotations;

namespace MovieBookingWeb.Models
{
    public class CreateMovieViewModel
    {
        [Required(ErrorMessage = "請輸入電影名稱")]
        [StringLength(200)]
        public string Title { get; set; } = "";

        [Required(ErrorMessage = "請選擇電影分級")]
        public string Rating { get; set; } = "";

        [Required(ErrorMessage = "請輸入電影片長")]
        [Range(1, 500, ErrorMessage = "片長必須介於 1 到 500 分鐘")]
        public int Duration { get; set; }

        [Required(ErrorMessage = "請選擇上映日期")]
        [DataType(DataType.Date)]
        public DateTime ReleaseDate { get; set; }

        [Url(ErrorMessage = "請輸入有效的網址")]
        public string? PosterURL { get; set; }

        [StringLength(2000, ErrorMessage = "電影簡介不可超過 2000 個字元")]
        public string? Description { get; set; }

        // 新增電影時一併建立的場次（可不填）
        public List<NewSessionRow> Sessions { get; set; } = new();
    }

    public class NewSessionRow
    {
        [Range(1, int.MaxValue, ErrorMessage = "請選擇場次的影廳")]
        public int TheaterID { get; set; }

        [Required(ErrorMessage = "請輸入場次的開演時間")]
        public DateTime? StartTime { get; set; }

        [Range(1, 10000, ErrorMessage = "票價必須介於 1 到 10000 元")]
        public decimal TicketBasePrice { get; set; }
    }
}
