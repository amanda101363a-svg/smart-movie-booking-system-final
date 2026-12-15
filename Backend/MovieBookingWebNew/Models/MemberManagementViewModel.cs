
namespace MovieBookingWeb.Models
{
    public class MemberManagementViewModel
    {
        public int MemberID { get; set; }

        public string Name { get; set; } = "";

        public string Phone { get; set; } = "";

        public string Email { get; set; } = "";

        public string Role { get; set; } = "";

        public DateTime CreatedAt { get; set; }
    }
}
