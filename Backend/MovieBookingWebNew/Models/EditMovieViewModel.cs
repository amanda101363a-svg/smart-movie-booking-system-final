
using System.ComponentModel.DataAnnotations;

namespace MovieBookingWeb.Models
{
    public class EditMovieViewModel
    {
        public int MovieID { get; set; }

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
    }
}
