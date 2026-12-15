using System.ComponentModel.DataAnnotations;

namespace MovieBookingWeb.Models
{
    public class MemberProfileViewModel
    {
        [Required(ErrorMessage = "請輸入姓名")]
        public string Name { get; set; } = "";

        [Required(ErrorMessage = "請輸入電話")]
        public string Phone { get; set; } = "";

        // 生日：填寫後不能自行修改（避免未成年者事後改生日）
        [DataType(DataType.Date)]
        public DateTime? BirthDate { get; set; }

        // 資料庫裡已經有生日時為 true，畫面上改成唯讀
        public bool BirthDateLocked { get; set; }

        public string Email { get; set; } = "";

        public DateTime CreatedAt { get; set; }
    }
}