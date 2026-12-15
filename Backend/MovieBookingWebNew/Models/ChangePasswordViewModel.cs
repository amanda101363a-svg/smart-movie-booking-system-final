using System.ComponentModel.DataAnnotations;

namespace MovieBookingWeb.Models
{
    public class ChangePasswordViewModel
    {
        [Required(ErrorMessage = "請輸入目前密碼")]
        public string CurrentPassword { get; set; } = "";

        [Required(ErrorMessage = "請輸入新密碼")]
        [MinLength(8, ErrorMessage = "新密碼至少需要 8 個字元")]
        [RegularExpression(
            @"^(?=.*[a-zA-Z])(?=.*\d).+$",
            ErrorMessage = "密碼至少需要包含一個英文字母及一個數字")]
        public string NewPassword { get; set; } = "";

        [Required(ErrorMessage = "請再次輸入新密碼")]
        [Compare("NewPassword", ErrorMessage = "兩次新密碼輸入不一致")]
        public string ConfirmNewPassword { get; set; } = "";
    }
}