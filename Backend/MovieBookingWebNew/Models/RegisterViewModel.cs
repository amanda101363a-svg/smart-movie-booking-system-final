
using System.ComponentModel.DataAnnotations;

namespace MovieBookingWeb.Models
{
    public class RegisterViewModel
    {
        [Required(ErrorMessage = "請輸入姓名")]
        public string Name { get; set; } = "";

        [Required(ErrorMessage = "請輸入電話")]
        public string Phone { get; set; } = "";

        [Required(ErrorMessage = "請輸入生日")]
        [DataType(DataType.Date)]
        public DateTime? BirthDate { get; set; }

        [Required(ErrorMessage = "請輸入 Email")]
        [EmailAddress(ErrorMessage = "Email 格式不正確")]
        public string Email { get; set; } = "";

        [Required(ErrorMessage = "請輸入密碼")]
        [MinLength(8, ErrorMessage = "密碼至少需要 8 個字元")]
        [RegularExpression(
            @"^(?=.*[a-zA-Z])(?=.*\d).+$",
            ErrorMessage = "密碼至少需要包含一個英文字母及一個數字")]
        public string Password { get; set; } = "";

        [Required(ErrorMessage = "請再次輸入密碼")]
        [Compare("Password", ErrorMessage = "兩次密碼輸入不一致")]
        public string ConfirmPassword { get; set; } = "";
    }
}
