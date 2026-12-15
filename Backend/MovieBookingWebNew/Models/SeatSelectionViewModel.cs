
namespace MovieBookingWeb.Models
{
    public class SeatSelectionViewModel
    {
        public MovieSession Session { get; set; } = new MovieSession();

        public List<SeatSelectionItem> Seats { get; set; } = new List<SeatSelectionItem>();

        public List<TicketType> TicketTypes { get; set; } = new List<TicketType>();
    }
}
