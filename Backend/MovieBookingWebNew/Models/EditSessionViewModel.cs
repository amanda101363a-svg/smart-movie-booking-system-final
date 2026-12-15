using System.ComponentModel.DataAnnotations;

namespace MovieBookingWeb.Models
{
    // 修改場次：欄位與新增相同，多一個場次編號
    public class EditSessionViewModel : CreateSessionViewModel
    {
        [Required]
        public int SessionID { get; set; }
    }
}
