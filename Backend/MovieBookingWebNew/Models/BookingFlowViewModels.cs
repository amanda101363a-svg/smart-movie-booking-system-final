namespace MovieBookingWeb.Models
{
    // 購票畫面（選日期／影城／場次／座位數）
    public class BookViewModel
    {
        public List<Movie> Movies { get; set; } = new();
        public Movie? Movie { get; set; }
        public List<MovieSession> Sessions { get; set; } = new();
        public int? SelectedSessionID { get; set; }
    }

    // 付款畫面
    public class CheckoutViewModel
    {
        public string MovieTitle { get; set; } = "";
        public MovieSession Session { get; set; } = new();
        public List<SeatSelectionItem> Seats { get; set; } = new();
        public List<TicketType> TicketTypes { get; set; } = new();
    }
}
