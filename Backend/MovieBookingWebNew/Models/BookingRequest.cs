namespace MovieBookingWeb.Models
{
    public class BookingRequest
    {
        public int SessionID { get; set; }

        // 與 SeatIDs 同順序：每個座位各自的票種
        public List<int> TicketTypeIDs { get; set; } = new List<int>();

        public List<int> SeatIDs { get; set; } = new List<int>();
    }
}