
using System.ComponentModel.DataAnnotations;

namespace MovieBookingWeb.Models
{
    public class LoginViewModel
    {
        [Required(ErrorMessage = "請輸入 Email")]
        [EmailAddress(ErrorMessage = "Email 格式不正確")]
        public string Email { get; set; } = "";

        [Required(ErrorMessage = "請輸入密碼")]
        public string Password { get; set; } = "";
    }
}
