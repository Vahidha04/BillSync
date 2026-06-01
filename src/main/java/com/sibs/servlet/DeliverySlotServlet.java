package com.sibs.servlet;
 
import com.sibs.dao.DBConnection;
import com.sibs.dao.SlotDAO;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
 
import org.json.JSONArray;
import org.json.JSONObject;
 
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Map;
 
public class DeliverySlotServlet extends HttpServlet {
 
    private static final SlotDAO slotDAO = new SlotDAO();
    private static final DateTimeFormatter TIME_FMT = DateTimeFormatter.ofPattern("hh:mm a");
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        resp.setContentType("application/json;charset=UTF-8");
        PrintWriter out = resp.getWriter();
        HttpSession session = req.getSession(false);
 
        if (session == null) { out.print("{\"error\":\"Not authenticated\"}"); return; }
 
        String action = req.getParameter("action");
 
        try {
            if ("admin".equals(action)) {
                handleAdminOverview(req, out, session);
                return;
            }
 
            Integer staffId = (Integer) session.getAttribute("deliveryStaffId");
            if (staffId == null) { out.print("{\"error\":\"Not a delivery staff session\"}"); return; }
 
            if ("today".equals(action)) {
                handleTodayBookings(staffId, out);
            } else {
                String dateParam = req.getParameter("date");
                LocalDate date = (dateParam != null && !dateParam.isEmpty())
                        ? LocalDate.parse(dateParam) : LocalDate.now();
                handleSlotList(staffId, date, out);
            }
 
        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"error\":\"" + esc(e.getMessage()) + "\"}");
        }
    }
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        resp.setContentType("application/json;charset=UTF-8");
        PrintWriter out = resp.getWriter();
        HttpSession session = req.getSession(false);
 
        String action = req.getParameter("action");
 
        if ("fixbonuses".equals(action) || "creditbonus".equals(action)) {
            handleAdminBonusAction(action, req, out, session);
            return;
        }
 
        Integer staffId = (session != null)
                ? (Integer) session.getAttribute("deliveryStaffId") : null;
        if (staffId == null) { out.print("{\"error\":\"Not authenticated\"}"); return; }
 
        try {
            switch (action == null ? "" : action) {
                case "book":    handleBook(req, staffId, out);   break;
                case "cancel":  handleCancel(req, staffId, out); break;
 
                case "refresh":
                    slotDAO.refreshBreakMinutes(staffId);
                    slotDAO.completeExpiredSlots(staffId);
                    out.print("{\"success\":true,\"message\":\"Break minutes refreshed.\"}");
                    break;
 
                case "sync": {
                    boolean bonusAwarded = slotDAO.syncDeliveriesAndCheckBonus(staffId);
                    JSONObject r = new JSONObject();
                    r.put("success", true);
                    r.put("bonusAwarded", bonusAwarded);
                    r.put("message", bonusAwarded
                            ? "\uD83C\uDFC6 \u20B950 bonus credited to your wallet!"
                            : "Deliveries synced!");
                    out.print(r);
                    break;
                }
 
                default:
                    out.print("{\"error\":\"Unknown action\"}");
            }
        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"error\":\"" + esc(e.getMessage()) + "\"}");
        }
    }
 
    // ── GET handlers ──────────────────────────────────────────────────────
 
    private void handleSlotList(int staffId, LocalDate date, PrintWriter out) throws Exception {
        slotDAO.completeExpiredSlots(staffId);
 
        List<Map<String, Object>> allSlots   = slotDAO.getAllSlots();
        List<Map<String, Object>> myBookings = slotDAO.getUpcomingBookings(staffId);
 
        Map<Integer, Map<String, Object>> bookingBySlot = new java.util.HashMap<>();
        for (Map<String, Object> b : myBookings) {
            if (date.equals(b.get("bookingDate")))
                bookingBySlot.put((Integer) b.get("slotId"), b);
        }
 
        Map<Integer, Integer> staffCounts    = slotDAO.getSlotStaffCounts(date);
        Map<Integer, Integer> deliveryCounts = slotDAO.getSlotDeliveryCounts(date);
 
        LocalTime now     = LocalTime.now();
        boolean   isToday = date.equals(LocalDate.now());
 
        JSONArray slots = new JSONArray();
        for (Map<String, Object> s : allSlots) {
            int       slotId = (int) s.get("slotId");
            LocalTime start  = (LocalTime) s.get("startTime");
            LocalTime end    = (LocalTime) s.get("endTime");
 
            boolean isPast   = isToday && end.isBefore(now);
            boolean isActive = isToday && !start.isAfter(now) && end.isAfter(now);
            boolean isFuture = !isToday || start.isAfter(now);
            boolean bookable = (isFuture || (!isToday)) && !isPast;
 
            Map<String, Object> booking = bookingBySlot.get(slotId);
 
            JSONObject jo = new JSONObject();
            jo.put("slotId",        slotId);
            jo.put("slotNumber",    s.get("slotNumber"));
            jo.put("label",         s.get("label"));
            jo.put("startTime",     start.format(TIME_FMT));
            jo.put("endTime",       end.format(TIME_FMT));
            jo.put("isActive",      isActive);
            jo.put("isPast",        isPast);
            jo.put("isFuture",      isFuture);
            jo.put("bookable",      bookable);
            jo.put("staffCount",    staffCounts.getOrDefault(slotId, 0));
            jo.put("deliveryCount", deliveryCounts.getOrDefault(slotId, 0));
 
            if (booking != null) {
                jo.put("booked",       true);
                jo.put("bookingId",    booking.get("bookingId"));
                jo.put("status",       booking.get("status"));
                jo.put("deliveries",   booking.get("deliveriesDone"));
                jo.put("bonusPaid",    booking.get("bonusPaid"));
                jo.put("breakMinutes", booking.get("breakMinutes"));
            } else {
                jo.put("booked", false);
            }
            slots.put(jo);
        }
 
        JSONObject result = new JSONObject();
        result.put("success", true);
        result.put("date",    date.toString());
        result.put("slots",   slots);
        out.print(result);
    }
 
    private void handleTodayBookings(int staffId, PrintWriter out) throws Exception {
        slotDAO.completeExpiredSlots(staffId);
        slotDAO.refreshBreakMinutes(staffId);
 
        List<Map<String, Object>> bookings = slotDAO.getTodayBookings(staffId);
        LocalTime now = LocalTime.now();
 
        JSONArray arr = new JSONArray();
        for (Map<String, Object> b : bookings) {
            LocalTime start    = (LocalTime) b.get("startTime");
            LocalTime end      = (LocalTime) b.get("endTime");
            boolean   isActive = !start.isAfter(now) && end.isAfter(now);
 
            JSONObject jo = new JSONObject();
            jo.put("bookingId",    b.get("bookingId"));
            jo.put("label",        b.get("label"));
            jo.put("status",       b.get("status"));
            jo.put("deliveries",   b.get("deliveriesDone"));
            jo.put("bonusPaid",    b.get("bonusPaid"));
            jo.put("breakMinutes", b.get("breakMinutes"));
            jo.put("isActive",     isActive);
            arr.put(jo);
        }
 
        JSONObject result = new JSONObject();
        result.put("success", true);
        result.put("slots",   arr);
        out.print(result);
    }
 
    /**
     * Admin slot overview.
     * FIX 3: staffDetail now includes "status" and "breakMinutes" so the
     * frontend can show the BLOCKED badge and break time.
     */
    private void handleAdminOverview(HttpServletRequest req, PrintWriter out,
                                     HttpSession session) throws Exception {
        String role = (String) session.getAttribute("role");
        if (!"admin".equals(role) && !"staff".equals(role)) {
            out.print("{\"error\":\"Access denied\"}"); return;
        }
 
        String    dateParam = req.getParameter("date");
        LocalDate date      = (dateParam != null && !dateParam.isEmpty())
                ? LocalDate.parse(dateParam) : LocalDate.now();
 
        List<Map<String, Object>> overview = slotDAO.getAdminSlotOverview(date);
        List<Map<String, Object>> perStaff = slotDAO.getAdminSlotStaffDetail(date);
 
        LocalTime now = LocalTime.now();
        int       currentSlotNumber = -1;
        JSONArray arr = new JSONArray();
 
        for (Map<String, Object> s : overview) {
            LocalTime start    = (LocalTime) s.get("startTime");
            LocalTime end      = (LocalTime) s.get("endTime");
            boolean   isActive = date.equals(LocalDate.now())
                    && !start.isAfter(now) && end.isAfter(now);
 
            if (isActive)
                currentSlotNumber = ((Number) s.get("slotNumber")).intValue();
 
            // ── FIX 3: include status + breakMinutes in every staffDetail entry ──
            JSONArray staffArr = new JSONArray();
            for (Map<String, Object> ps : perStaff) {
                if (!s.get("slotId").equals(ps.get("slotId"))) continue;
 
                JSONObject sjo = new JSONObject();
                sjo.put("staffId",      ps.get("staffId"));
                sjo.put("staffName",    ps.get("staffName"));
                sjo.put("bookingId",    ps.get("bookingId"));
                sjo.put("deliveries",   ps.get("deliveriesDone"));
                sjo.put("bonusPaid",    ps.get("bonusPaid"));
                // ✅ These two were missing — Fix 3 adds them:
                sjo.put("status",       ps.getOrDefault("status", "BOOKED"));
                sjo.put("breakMinutes", ps.getOrDefault("breakMinutes", 0));
                staffArr.put(sjo);
            }
 
            JSONObject jo = new JSONObject();
            jo.put("slotId",          s.get("slotId"));
            jo.put("slotNumber",      s.get("slotNumber"));
            jo.put("label",           s.get("label"));
            jo.put("isActive",        isActive);
            jo.put("staffCount",      s.get("staffCount"));
            jo.put("deliveriesTotal", s.get("deliveriesTotal"));
            jo.put("bonusTotal",      s.getOrDefault("bonusTotal", 0));
            jo.put("staffNames",      s.get("staffNames") != null ? s.get("staffNames") : "");
            jo.put("staffDetail",     staffArr);
            arr.put(jo);
        }
 
        JSONObject result = new JSONObject();
        result.put("success",     true);
        result.put("date",        date.toString());
        result.put("currentSlot", currentSlotNumber);
        result.put("slots",       arr);
        out.print(result);
    }
 
    // ── POST handlers ─────────────────────────────────────────────────────
 
    private void handleBook(HttpServletRequest req, int staffId, PrintWriter out) throws Exception {
        String slotIdP = req.getParameter("slotId");
        String dateP   = req.getParameter("date");
 
        if (slotIdP == null || dateP == null || slotIdP.isBlank() || dateP.isBlank()) {
            out.print("{\"error\":\"slotId and date are required\"}"); return;
        }
        int       slotId = Integer.parseInt(slotIdP);
        LocalDate date   = LocalDate.parse(dateP);

        // ✅ Declare here so they're accessible in both try blocks below
        String slotLabel = null, startTime = null, endTime = null;

        try {
            int bookingId = slotDAO.bookSlot(staffId, slotId, date);
                  try {
                 // Fetch staff email + name + slot details
                 String staffEmail = null, staffFirstName = null;
             try (Connection ec = DBConnection.getConnection();
                  PreparedStatement ep = ec.prepareStatement(
                      "SELECT email, first_name FROM users WHERE id=?")) {
                 ep.setInt(1, staffId);
                 java.sql.ResultSet er = ep.executeQuery();
                 if (er.next()) {
                     staffEmail     = er.getString("email");
                     staffFirstName = er.getString("first_name");
                 }
             }

         
             try (Connection sc = DBConnection.getConnection();
                  PreparedStatement sp = sc.prepareStatement(
                      "SELECT label, start_time, end_time FROM delivery_slots WHERE slot_id=?")) {
                 sp.setInt(1, slotId);
                 java.sql.ResultSet sr = sp.executeQuery();
                 if (sr.next()) {
                     slotLabel = sr.getString("label");
                     startTime = sr.getTime("start_time").toLocalTime()
                                   .format(DateTimeFormatter.ofPattern("hh:mm a"));
                     endTime   = sr.getTime("end_time").toLocalTime()
                                   .format(DateTimeFormatter.ofPattern("hh:mm a"));
                 }
             }

             if (staffEmail != null && slotLabel != null) {
                 final String fe = staffEmail, fn = staffFirstName, sl = slotLabel,
                              st = startTime, et = endTime, dt = date.toString();
                 final int bid = bookingId;
                 new Thread(() ->
                     com.sibs.dao.EmailService.sendSlotBookedConfirmation(fe, fn, sl, dt, st, et, bid)
                 ).start();
             }
         } catch (Exception emailEx) {
             emailEx.printStackTrace(); // never block the booking flow
         }
    
                  try (Connection nc = DBConnection.getConnection()) {
                	    // Fetch staff name
                	    String staffName = "Staff #" + staffId;
                	    try (PreparedStatement np = nc.prepareStatement(
                	            "SELECT CONCAT(first_name, ' ', last_name) AS full_name FROM users WHERE id=?")) {
                	        np.setInt(1, staffId);
                	        java.sql.ResultSet nr = np.executeQuery();
                	        if (nr.next() && nr.getString("full_name") != null)
                	            staffName = nr.getString("full_name");
                	    } catch (Exception ignored2) {}

                	    // Admin panel — with name + ID
                	    insertStaffNotif(nc, null, "SLOT_BOOKED",
                	        staffName + " (#" + staffId + ") Booked a Slot",
                	        "Slot: " + (slotLabel != null ? slotLabel : "ID " + slotId) +
                	        " · Date: " + date.toString() + " · Booking #" + bookingId);

                	    // ➕ Delivery staff personal notification
                	    try (PreparedStatement dn = nc.prepareStatement(
                	            "INSERT INTO delivery_notifications " +
                	            "(user_id, title, message, type, is_read, created_at) " +
                	            "VALUES (?, ?, ?, 'SLOT_BOOKED', 0, NOW())")) {
                	        dn.setInt(1, staffId);
                	        dn.setString(2, "📅 Slot Booked Successfully");
                	        dn.setString(3, "Your slot " +
                	                        (slotLabel != null ? "\"" + slotLabel + "\"" : "#" + slotId) +
                	                        " on " + date.toString() +
                	                        (startTime != null ? " (" + startTime + " – " + endTime + ")" : "") +
                	                        " is confirmed. Booking ID: #" + bookingId);
                	        dn.executeUpdate();
                	    }
                	} catch (Exception ignored) {}
            JSONObject result = new JSONObject();
            result.put("success",   true);
            result.put("bookingId", bookingId);
            result.put("message",   "Slot booked successfully!");
            out.print(result);
        } catch (IllegalArgumentException e) {
            JSONObject result = new JSONObject();
            result.put("success", false);
            result.put("error",   e.getMessage());
            out.print(result);
        }
    }
 
    private void handleCancel(HttpServletRequest req, int staffId, PrintWriter out) throws Exception {
        String bookingIdP = req.getParameter("bookingId");
        if (bookingIdP == null || bookingIdP.isBlank()) {
            out.print("{\"error\":\"bookingId required\"}"); return;
        }
 
        int     bookingId = Integer.parseInt(bookingIdP);
        boolean ok        = slotDAO.cancelBooking(bookingId, staffId);
 
        JSONObject result = new JSONObject();
        result.put("success", ok);
        result.put("message", ok
                ? "Booking cancelled."
                : "Cannot cancel: slot may have already started or is not yours.");
        out.print(result);
    }
 
    private void handleAdminBonusAction(String action, HttpServletRequest req,
                                         PrintWriter out, HttpSession session) {
        try {
            if (session == null) { out.print("{\"error\":\"Not authenticated\"}"); return; }
            String role = (String) session.getAttribute("role");
            if (!"admin".equals(role) && !"staff".equals(role)) { out.print("{\"error\":\"Access denied\"}"); return; }
 
            if ("creditbonus".equals(action)) {
                String bookingIdP = req.getParameter("bookingId");
                String staffIdP   = req.getParameter("staffId");
 
                if (bookingIdP == null || staffIdP == null
                        || bookingIdP.isBlank() || staffIdP.isBlank()) {
                    out.print("{\"error\":\"bookingId and staffId are required\"}"); return;
                }
 
                int bookingId = Integer.parseInt(bookingIdP);
                int staffId   = Integer.parseInt(staffIdP);
 
                boolean credited = slotDAO.creditBonusForBooking(bookingId, staffId);
 
                JSONObject result = new JSONObject();
                result.put("success", credited);
                result.put("message", credited
                        ? "\uD83C\uDFC6 \u20B950 bonus credited successfully!"
                        : "Bonus already paid or booking not found.");
                out.print(result);
 
            } else {
                String    dateParam = req.getParameter("date");
                LocalDate date      = (dateParam != null && !dateParam.isEmpty())
                        ? LocalDate.parse(dateParam) : LocalDate.now();
 
                List<Integer> awarded = slotDAO.checkAndAwardMissedBonuses(date);
 
                JSONObject result = new JSONObject();
                result.put("success",  true);
                result.put("date",     date.toString());
                result.put("count",    awarded.size());
                result.put("staffIds", new JSONArray(awarded));
                result.put("message",  awarded.isEmpty()
                        ? "No missed bonuses found for " + date
                        : "\uD83C\uDFC6 Credited \u20B950 bonus to " + awarded.size() + " staff member(s).");
                out.print(result);
            }
 
        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"error\":\"" + esc(e.getMessage()) + "\"}");
        }
    }
    private void insertStaffNotif(Connection c, Integer staffId, String type,
            String title, String meta) throws SQLException {
String sql =
"INSERT INTO staff_notifications " +
"(staff_id, notif_type, title, meta, is_read, created_at) " +
"VALUES (?, ?, ?, ?, 0, NOW())";
try (PreparedStatement ps = c.prepareStatement(sql)) {
if (staffId == null) ps.setNull(1, java.sql.Types.INTEGER);
else                 ps.setInt(1, staffId);
ps.setString(2, type);
ps.setString(3, title);
ps.setString(4, meta);
ps.executeUpdate();
}
}
    private String esc(String s) {
        if (s == null) return "Server error";
        return s.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}
 