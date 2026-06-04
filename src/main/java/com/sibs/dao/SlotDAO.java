package com.sibs.dao;

import java.sql.*;
import java.sql.Date;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.*;

/**
* SlotDAO — all DB access for the 2-hour delivery slot system.
*
* TABLE NAMES (authoritative):
*   delivery_slots            — slot definitions (slot_id, slot_number, label, start_time, end_time)
*                               12 slots × 2 hrs = full 24 hrs (00:00–24:00)
*   staff_slot_bookings       — per-staff bookings (booking_id, staff_id, slot_id, booking_date,
*                               status, deliveries_done, bonus_paid, break_minutes, created_at)
*   slot_bonus_payouts        — bonus audit trail
*   staff_wallet_transactions — wallet ledger
*   users                     — ALL users incl. delivery staff (id, wallet_balance, role …)
*                               delivery staff have role = 'delivery_staff'
*   break_logs                — break windows (staff_id, break_start, break_end, work_date)
*   delivery_assignments      — order assignments (delivery_staff_id, delivery_status, delivered_at)
*
* Slot rules:
*   • 12 slots/day, 2 hrs each, 00:00–24:00
*   • Staff can prebook any future slot; cancel before it goes ACTIVE
*   • Slot activates when wall-clock enters the window
*   • Break > 10 min inside a slot → status = BLOCKED (no bonus)
*   • 5+ deliveries completed in a slot → ₹50 credited (once per booking_id)
*/
public class SlotDAO {

   // ─────────────────────────────────────────────────────────────────────
   //  SLOTS — read
   // ─────────────────────────────────────────────────────────────────────

   /** All 12 slot definitions (static; changes rarely). */
   public List<Map<String, Object>> getAllSlots() throws SQLException {
       List<Map<String, Object>> list = new ArrayList<>();
       String sql = "SELECT slot_id, slot_number, label, start_time, end_time " +
                    "FROM delivery_slots ORDER BY slot_number";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql);
            ResultSet rs = ps.executeQuery()) {
           while (rs.next()) {
               Map<String, Object> m = new LinkedHashMap<>();
               m.put("slotId",     rs.getInt("slot_id"));
               m.put("slotNumber", rs.getInt("slot_number"));
               m.put("label",      rs.getString("label"));
               m.put("startTime",  rs.getTime("start_time").toLocalTime());
               m.put("endTime",    rs.getTime("end_time").toLocalTime());
               list.add(m);
           }
       }
       return list;
   }

   /**
    * Returns the slot_id whose window contains the current time,
    * or -1 if outside all slot windows.
    * NOTE: The last slot uses end_time = '23:59:59' in the DB to represent midnight.
    */
   public int getCurrentSlotId() throws SQLException {
       String sql = "SELECT slot_id FROM delivery_slots " +
                    "WHERE start_time <= CURTIME() AND end_time > CURTIME() LIMIT 1";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql);
            ResultSet rs = ps.executeQuery()) {
           return rs.next() ? rs.getInt("slot_id") : -1;
       }
   }

   // ─────────────────────────────────────────────────────────────────────
   //  BOOKINGS — read
   // ─────────────────────────────────────────────────────────────────────

   /** All bookings for a staff member from today onwards (for "My Slots" view). */
   public List<Map<String, Object>> getUpcomingBookings(int staffId) throws SQLException {
       String sql =
           "SELECT ssb.booking_id, ssb.slot_id, ssb.booking_date, ssb.status, " +
           "       ssb.deliveries_done, ssb.bonus_paid, ssb.break_minutes, " +
           "       ds.label, ds.start_time, ds.end_time " +
           "FROM staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "WHERE ssb.staff_id = ? AND ssb.booking_date >= CURDATE() " +
           "ORDER BY ssb.booking_date, ds.start_time";
       return fetchBookings(sql, staffId);
   }

   /** All bookings for today (for dashboard punch card area). */
   public List<Map<String, Object>> getTodayBookings(int staffId) throws SQLException {
       String sql =
           "SELECT ssb.booking_id, ssb.slot_id, ssb.booking_date, ssb.status, " +
           "       ssb.deliveries_done, ssb.bonus_paid, ssb.break_minutes, " +
           "       ds.label, ds.start_time, ds.end_time " +
           "FROM staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "WHERE ssb.staff_id = ? AND ssb.booking_date = CURDATE() " +
           "ORDER BY ds.start_time";
       return fetchBookings(sql, staffId);
   }

   /**
    * How many staff are booked in each slot for a given date.
    * Returns: slotId → staffCount
    */
   public Map<Integer, Integer> getSlotStaffCounts(LocalDate date) throws SQLException {
       Map<Integer, Integer> counts = new LinkedHashMap<>();
       String sql =
           "SELECT slot_id, COUNT(DISTINCT staff_id) AS cnt " +
           "FROM staff_slot_bookings " +
           "WHERE booking_date = ? AND status NOT IN ('CANCELLED') " +
           "GROUP BY slot_id";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setDate(1, Date.valueOf(date));
           try (ResultSet rs = ps.executeQuery()) {
               while (rs.next())
                   counts.put(rs.getInt("slot_id"), rs.getInt("cnt"));
           }
       }
       return counts;
   }

   /**
    * How many deliveries completed in each slot for a given date (all staff).
    * Returns: slotId → deliveryCount
    */
   public Map<Integer, Integer> getSlotDeliveryCounts(LocalDate date) throws SQLException {
       Map<Integer, Integer> counts = new LinkedHashMap<>();
       String sql =
           "SELECT slot_id, SUM(deliveries_done) AS total " +
           "FROM staff_slot_bookings " +
           "WHERE booking_date = ? AND status NOT IN ('CANCELLED') " +
           "GROUP BY slot_id";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setDate(1, Date.valueOf(date));
           try (ResultSet rs = ps.executeQuery()) {
               while (rs.next())
                   counts.put(rs.getInt("slot_id"), rs.getInt("total"));
           }
       }
       return counts;
   }

   /**
    * Returns the active booking_id for a staff member in the current slot, or -1 if none.
    */
   public int getActiveBookingId(int staffId) throws SQLException {
       String sql =
           "SELECT ssb.booking_id " +
           "FROM staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "WHERE ssb.staff_id = ? AND ssb.booking_date = CURDATE() " +
           "  AND ds.start_time <= CURTIME() AND ds.end_time > CURTIME() " +
           "  AND ssb.status IN ('BOOKED','ACTIVE') " +
           "LIMIT 1";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, staffId);
           try (ResultSet rs = ps.executeQuery()) {
               return rs.next() ? rs.getInt("booking_id") : -1;
           }
       }
   }

   // ─────────────────────────────────────────────────────────────────────
   //  BOOKINGS — write
   // ─────────────────────────────────────────────────────────────────────

   /**
    * Prebook a slot.
    * Returns the new booking_id.
    * Throws IllegalArgumentException for business-rule violations.
    */

public int bookSlot(int staffId, int slotId, LocalDate date) throws SQLException {

    // 1. Reject past dates entirely
    if (date.isBefore(LocalDate.now()))
        throw new IllegalArgumentException("Cannot book a slot in the past.");

    // 2. For today: reject any slot whose start time has already passed (including currently active slots)
    if (date.equals(LocalDate.now())) {
        LocalTime slotStart = getSlotStartTime(slotId);
        if (slotStart != null && !LocalTime.now().isBefore(slotStart))
            throw new IllegalArgumentException(
                "This slot has already started or is currently active — booking not allowed.");
    }

    // 3. Duplicate booking check
    String checkSql =
        "SELECT COUNT(*) FROM staff_slot_bookings " +
        "WHERE staff_id = ? AND slot_id = ? AND booking_date = ? " +
        "  AND status NOT IN ('CANCELLED')";
    try (Connection c = DBConnection.getConnection();
         PreparedStatement chk = c.prepareStatement(checkSql)) {
        chk.setInt(1, staffId);
        chk.setInt(2, slotId);
        chk.setDate(3, Date.valueOf(date));
        try (ResultSet rs = chk.executeQuery()) {
            if (rs.next() && rs.getInt(1) > 0)
                throw new IllegalArgumentException("You already have a booking for this slot.");
        }
    }

    // 4. Insert
    String sql =
        "INSERT INTO staff_slot_bookings " +
        "(staff_id, slot_id, booking_date, status, deliveries_done, bonus_paid, break_minutes) " +
        "VALUES (?, ?, ?, 'BOOKED', 0, 0, 0)";
    try (Connection c = DBConnection.getConnection();
         PreparedStatement ps = c.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
        ps.setInt(1, staffId);
        ps.setInt(2, slotId);
        ps.setDate(3, Date.valueOf(date));
        ps.executeUpdate();
        try (ResultSet gk = ps.getGeneratedKeys()) {
            if (gk.next()) return gk.getInt(1);
            throw new SQLException("Insert did not return a generated key.");
        }
    }
}
/**
 * Today's slot bookings for a delivery staff member with delivery counts.
 * Returns: bookingId, slotId, label, startTime, endTime, status,
 *          deliveriesDone, bonusPaid, breakMinutes
 */
public List<Map<String, Object>> getTodaySlotSummary(int staffId) throws SQLException {
    String sql =
        "SELECT ssb.booking_id, ssb.slot_id, ssb.status, " +
        "       ssb.deliveries_done, ssb.bonus_paid, ssb.break_minutes, " +
        "       ds.label, ds.start_time, ds.end_time " +
        "FROM staff_slot_bookings ssb " +
        "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
        "WHERE ssb.staff_id = ? AND ssb.booking_date = CURDATE() " +
        "  AND ssb.status NOT IN ('CANCELLED') " +
        "ORDER BY ds.start_time";

    List<Map<String, Object>> list = new ArrayList<>();
    try (Connection c = DBConnection.getConnection();
         PreparedStatement ps = c.prepareStatement(sql)) {
        ps.setInt(1, staffId);
        try (ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("bookingId",      rs.getInt("booking_id"));
                m.put("slotId",         rs.getInt("slot_id"));
                m.put("label",          rs.getString("label"));
                m.put("startTime",      rs.getTime("start_time").toLocalTime().toString());
                m.put("endTime",        rs.getTime("end_time").toLocalTime().toString());
                m.put("status",         rs.getString("status"));
                m.put("deliveriesDone", rs.getInt("deliveries_done"));
                m.put("bonusPaid",      rs.getBoolean("bonus_paid"));
                m.put("breakMinutes",   rs.getInt("break_minutes"));
                list.add(m);
            }
        }
    }
    return list;
}
   /**
    * Cancel a booking (only allowed if status = BOOKED and slot hasn't started yet).
    */
   public boolean cancelBooking(int bookingId, int staffId) throws SQLException {
       String sql =
           "UPDATE staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "SET ssb.status = 'CANCELLED' " +
           "WHERE ssb.booking_id = ? AND ssb.staff_id = ? " +
           "  AND ssb.status = 'BOOKED' " +
           "  AND (ssb.booking_date > CURDATE() " +
           "    OR (ssb.booking_date = CURDATE() AND ds.start_time > CURTIME()))";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, bookingId);
           ps.setInt(2, staffId);
           return ps.executeUpdate() > 0;
       }
   }

   /**
    * Mark a booking as ACTIVE (called when the slot window opens and staff is online).
    */
   public void activateBooking(int bookingId) throws SQLException {
       String sql = "UPDATE staff_slot_bookings SET status='ACTIVE' " +
                    "WHERE booking_id=? AND status='BOOKED'";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, bookingId);
           ps.executeUpdate();
       }
   }

   /**
    * Increment deliveries_done for the active booking in the current slot window.
    * Returns true if the Rs.50 bonus was just awarded.
    *
    * MUST be called inside the delivery-complete transaction from DeliveryStaffServlet.
    * The caller's Connection is passed in so this participates in the same transaction.
    */
   public boolean incrementDeliveryAndCheckBonus(int staffId, Connection conn) throws SQLException {
       String findSql =
           "SELECT ssb.booking_id, ssb.deliveries_done, ssb.bonus_paid " +
           "FROM staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "WHERE ssb.staff_id = ? AND ssb.booking_date = CURDATE() " +
           "  AND ds.start_time <= CURTIME() AND ds.end_time > CURTIME() " +
           "  AND ssb.status IN ('BOOKED','ACTIVE') " +
           "LIMIT 1";
       try (PreparedStatement ps = conn.prepareStatement(findSql)) {
           ps.setInt(1, staffId);
           try (ResultSet rs = ps.executeQuery()) {
               if (!rs.next()) return false;

               int     bookingId      = rs.getInt("booking_id");
               int     deliveriesDone = rs.getInt("deliveries_done");
               boolean bonusPaid      = rs.getBoolean("bonus_paid");
               int     newCount       = deliveriesDone + 1;

               try (PreparedStatement upd = conn.prepareStatement(
                       "UPDATE staff_slot_bookings " +
                       "SET deliveries_done = ?, status = 'ACTIVE' " +
                       "WHERE booking_id = ?")) {
                   upd.setInt(1, newCount);
                   upd.setInt(2, bookingId);
                   upd.executeUpdate();
               }

               if (newCount >= 5 && !bonusPaid) {
            	    // Fetch staff name for richer admin notification
            	    String staffName = "Staff #" + staffId;
            	    try (PreparedStatement np = conn.prepareStatement(
            	            "SELECT CONCAT(first_name, ' ', last_name) AS full_name FROM users WHERE id=?")) {
            	        np.setInt(1, staffId);
            	        ResultSet nr = np.executeQuery();
            	        if (nr.next() && nr.getString("full_name") != null)
            	            staffName = nr.getString("full_name");
            	    } catch (Exception ignored) {}

            	    // Admin panel — with name + ID
            	    try (PreparedStatement notif = conn.prepareStatement(
            	            "INSERT INTO staff_notifications " +
            	            "(staff_id, notif_type, title, meta, is_read, created_at) " +
            	            "VALUES (NULL, 'BONUS_READY', ?, ?, 0, NOW())")) {
            	        notif.setString(1, staffName + " (#" + staffId + ") completed 5 Deliveries — Bonus Ready!");
            	        notif.setString(2, "₹50 bonus auto-credited · Booking #" + bookingId);
            	        notif.executeUpdate();
            	    }

            	    awardBonus(staffId, bookingId, newCount, conn);

            	    // ➕ Delivery staff personal notification
            	    try (PreparedStatement dn = conn.prepareStatement(
            	            "INSERT INTO delivery_notifications " +
            	            "(user_id, title, message, type, is_read, created_at) " +
            	            "VALUES (?, ?, ?, 'BONUS_CREDITED', 0, NOW())")) {
            	        dn.setInt(1, staffId);
            	        dn.setString(2, "🏆 ₹50 Bonus Credited to Your Wallet!");
            	        dn.setString(3, "You completed " + newCount +
            	                        " deliveries in Booking #" + bookingId +
            	                        ". ₹50 has been added to your wallet automatically!");
            	        dn.executeUpdate();
            	    } catch (Exception ignored) {}

            	    return true;
            	}
               return false;
           }
       }
   }

   /**
    * Recalculate deliveries_done from actual completed delivery_assignments
    * for the CURRENT active slot. Awards bonus if >= 5 and not already paid.
    * Uses its own connection (called from sync endpoint, outside a transaction).
    */
   public boolean syncDeliveriesAndCheckBonus(int staffId) throws SQLException {
       String sql =
           "SELECT ssb.booking_id, ssb.bonus_paid, " +
           "       COUNT(da.assignment_id) AS actual_count " +
           "FROM staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "LEFT JOIN delivery_assignments da " +
           "       ON da.delivery_staff_id = ? " +
           "      AND da.delivery_status = 'DELIVERED' " +
           "      AND TIME(da.delivered_at) >= ds.start_time " +
           "      AND TIME(da.delivered_at) <  ds.end_time " +
           "      AND DATE(da.delivered_at) = CURDATE() " +
           "WHERE ssb.staff_id = ? AND ssb.booking_date = CURDATE() " +
           "  AND ds.start_time <= CURTIME() AND ds.end_time > CURTIME() " +
           "  AND ssb.status IN ('BOOKED','ACTIVE') " +
           "GROUP BY ssb.booking_id, ssb.bonus_paid " +
           "LIMIT 1";

       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, staffId);
           ps.setInt(2, staffId);
           try (ResultSet rs = ps.executeQuery()) {
               if (!rs.next()) return false;

               int     bookingId   = rs.getInt("booking_id");
               boolean bonusPaid   = rs.getBoolean("bonus_paid");
               int     actualCount = rs.getInt("actual_count");

               try (PreparedStatement upd = c.prepareStatement(
                       "UPDATE staff_slot_bookings " +
                       "SET deliveries_done = ?, status = 'ACTIVE' " +
                       "WHERE booking_id = ?")) {
                   upd.setInt(1, actualCount);
                   upd.setInt(2, bookingId);
                   upd.executeUpdate();
               }

               if (actualCount >= 5 && !bonusPaid) {
                   awardBonus(staffId, bookingId, actualCount, c);
                   return true;
               }
               return false;
           }
       }
   }

   // ─────────────────────────────────────────────────────────────────────
   //  BONUS — admin backfill
   // ─────────────────────────────────────────────────────────────────────

   /**
    * Scans ALL bookings on a given date where deliveries_done >= 5 and bonus_paid = 0,
    * and awards the Rs.50 bonus for each missed case.
    *
    * Call this:
    *   - From the admin "Recalculate Bonuses" button in the slot overview page
    *   - As a nightly scheduled job (e.g. at 23:55 each night)
    *   - Immediately after DB migration to fix historical misses (e.g. abhi's slot on 2026-05-12)
    *
    * Each bonus is committed in its own transaction so one failure doesn't block the rest.
    *
    * @return list of staffIds that received a bonus in this run (for logging/display)
    */
   public List<Integer> checkAndAwardMissedBonuses(LocalDate date) throws SQLException {
       String findSql =
           "SELECT ssb.booking_id, ssb.staff_id, ssb.deliveries_done " +
           "FROM staff_slot_bookings ssb " +
           "JOIN users u ON u.id = ssb.staff_id AND u.role = 'delivery_staff' " +
           "WHERE ssb.booking_date = ? " +
           "  AND ssb.deliveries_done >= 5 " +
           "  AND ssb.bonus_paid = 0 " +
           "  AND ssb.status NOT IN ('CANCELLED') " +
           "ORDER BY ssb.booking_id";

       List<Integer> awarded = new ArrayList<>();

       try (Connection c = DBConnection.getConnection()) {
           // Collect rows first — don't hold a ResultSet open during updates
           List<int[]> rows = new ArrayList<>();
           try (PreparedStatement ps = c.prepareStatement(findSql)) {
               ps.setDate(1, Date.valueOf(date));
               try (ResultSet rs = ps.executeQuery()) {
                   while (rs.next()) {
                       rows.add(new int[]{
                           rs.getInt("booking_id"),
                           rs.getInt("staff_id"),
                           rs.getInt("deliveries_done")
                       });
                   }
               }
           }

           for (int[] row : rows) {
               int bookingId  = row[0];
               int staffId    = row[1];
               int deliveries = row[2];

               c.setAutoCommit(false);
               try {
                   awardBonus(staffId, bookingId, deliveries, c);
                   c.commit();
                   awarded.add(staffId);
               } catch (SQLException e) {
                   c.rollback();
                   System.err.println("[SlotDAO] checkAndAwardMissedBonuses failed: " +
                       "bookingId=" + bookingId + " staffId=" + staffId + ": " + e.getMessage());
               } finally {
                   c.setAutoCommit(true);
               }
           }
       }

       return awarded;
   }

   // ─────────────────────────────────────────────────────────────────────
   //  BREAK / EXPIRY
   // ─────────────────────────────────────────────────────────────────────

   /**
    * Refresh break_minutes for all of a staff member's active bookings today.
    * Blocks the slot if break > 10 min. Call after any break ends.
    */
   public void refreshBreakMinutes(int staffId) throws SQLException {
       String sql =
           "SELECT ssb.booking_id, ssb.status, " +
           "       TIMESTAMP(ssb.booking_date, ds.start_time) AS slot_start, " +
           "       TIMESTAMP(ssb.booking_date, ds.end_time)   AS slot_end " +
           "FROM staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "WHERE ssb.staff_id = ? AND ssb.booking_date = CURDATE() " +
           "  AND ssb.status IN ('BOOKED','ACTIVE','BLOCKED','COMPLETED')";

       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, staffId);
           try (ResultSet rs = ps.executeQuery()) {
               while (rs.next()) {
                   int       bookingId = rs.getInt("booking_id");
                   Timestamp slotStart = rs.getTimestamp("slot_start");
                   Timestamp slotEnd   = rs.getTimestamp("slot_end");
                   int       breakMin  = getBreakMinutesInWindow(staffId, slotStart, slotEnd, c);

                   String upd =
                		    "UPDATE staff_slot_bookings " +
                		    "SET break_minutes = ?, " +
                		    "    status = IF(? > 10 AND status IN ('BOOKED','ACTIVE','COMPLETED'), 'BLOCKED', status) " +
                		    "WHERE booking_id = ?";
                		try (PreparedStatement u = c.prepareStatement(upd)) {
                		    u.setInt(1, breakMin);
                		    u.setInt(2, breakMin);
                		    u.setInt(3, bookingId);
                		    u.executeUpdate();
                		}

                		// ── Auto-offline + notify if break exceeded 10 min ──
                		if (breakMin > 10) {

                		    // Step 1: Fetch staff name ONCE — used in both notification paths
                		    String staffName = "Staff #" + staffId;
                		    try (PreparedStatement np = c.prepareStatement(
                		            "SELECT CONCAT(first_name, ' ', last_name) AS full_name FROM users WHERE id=?")) {
                		        np.setInt(1, staffId);
                		        ResultSet nr = np.executeQuery();
                		        if (nr.next() && nr.getString("full_name") != null)
                		            staffName = nr.getString("full_name");
                		    } catch (Exception ignored) {}

                		    // Step 2: Try to offline the staff (only works if they're ONLINE or BREAK)
                		    int changed = 0;
                		    try (PreparedStatement off = c.prepareStatement(
                		            "UPDATE users SET status='OFFLINE', is_online=0 " +
                		            "WHERE id=? AND status IN ('ONLINE','BREAK')")) {
                		        off.setInt(1, staffId);
                		        changed = off.executeUpdate();
                		    }

                		    // Step 3: If they were online/break, close break log + send auto-offline notifications
                		    if (changed > 0) {
                		        // Close any open break log
                		        try (PreparedStatement bl = c.prepareStatement(
                		                "UPDATE break_logs SET break_end=NOW() " +
                		                "WHERE staff_id=? AND break_end IS NULL")) {
                		            bl.setInt(1, staffId);
                		            bl.executeUpdate();
                		        }

                		        // Admin panel — auto-offline notification
                		        try (PreparedStatement notif = c.prepareStatement(
                		                "INSERT INTO staff_notifications " +
                		                "(staff_id, notif_type, title, meta, is_read, created_at) " +
                		                "VALUES (NULL, 'AUTO_OFFLINE', ?, ?, 0, NOW())")) {
                		            notif.setString(1, staffName + " (#" + staffId + ") Auto-Offlined — Break Exceeded 10 Min");
                		            notif.setString(2, "Break=" + breakMin + " min · Booking #" + bookingId + " → BLOCKED");
                		            notif.executeUpdate();
                		        } catch (Exception ignored) {}

                		        // Delivery staff — auto-offline personal notification
                		        try (PreparedStatement dn = c.prepareStatement(
                		                "INSERT INTO delivery_notifications " +
                		                "(user_id, title, message, type, is_read, created_at) " +
                		                "VALUES (?, ?, ?, 'AUTO_OFFLINE', 0, NOW())")) {
                		            dn.setInt(1, staffId);
                		            dn.setString(2, "⏰ You Were Taken Offline Automatically");
                		            dn.setString(3, "Your break exceeded 10 minutes (" + breakMin +
                		                            " min). You have been taken offline and Booking #" +
                		                            bookingId + " is now BLOCKED.");
                		            dn.executeUpdate();
                		        } catch (Exception ignored) {}

                		        // Email
                		        try {
                		            String staffEmail = null, staffFirstName = null;
                		            try (PreparedStatement ep = c.prepareStatement(
                		                    "SELECT email, first_name FROM users WHERE id=?")) {
                		                ep.setInt(1, staffId);
                		                java.sql.ResultSet er = ep.executeQuery();
                		                if (er.next()) {
                		                    staffEmail     = er.getString("email");
                		                    staffFirstName = er.getString("first_name");
                		                }
                		            }
                		            if (staffEmail != null) {
                		                final String fe = staffEmail, fn = staffFirstName;
                		                final int bid = bookingId, bm = breakMin;
                		                new Thread(() ->
                		                    com.sibs.dao.EmailService.sendSlotBlockedNotification(fe, fn, bid, bm)
                		                ).start();
                		            }
                		        } catch (Exception ignored) {}

                		        System.out.println("[SlotDAO] Staff " + staffId +
                		            " auto-offlined — break=" + breakMin + "min in bookingId=" + bookingId);
                		    }

                		    // Step 4: BLOCKED notification fires regardless of online status
                		    // This covers the case where slot was already COMPLETED when re-evaluated
                		    // Check if a BLOCKED notification was already sent for this booking to avoid duplicates
                		    int alreadyNotified = 0;
                		    try (PreparedStatement chk = c.prepareStatement(
                		            "SELECT COUNT(*) FROM staff_notifications " +
                		            "WHERE notif_type='SLOT_BLOCKED' AND meta LIKE ?")) {
                		        chk.setString(1, "%Booking #" + bookingId + "%");
                		        ResultSet cr = chk.executeQuery();
                		        if (cr.next()) alreadyNotified = cr.getInt(1);
                		    } catch (Exception ignored) {}

                		    if (alreadyNotified == 0) {
                		        // Admin panel — slot blocked notification
                		        try (PreparedStatement notif = c.prepareStatement(
                		                "INSERT INTO staff_notifications " +
                		                "(staff_id, notif_type, title, meta, is_read, created_at) " +
                		                "VALUES (NULL, 'SLOT_BLOCKED', ?, ?, 0, NOW())")) {
                		            notif.setString(1, staffName + " (#" + staffId + ") — Slot BLOCKED");
                		            notif.setString(2, "Break=" + breakMin + " min > 10 min · Booking #" + bookingId);
                		            notif.executeUpdate();
                		        } catch (Exception ignored) {}

                		        // Delivery staff — slot blocked personal notification
                		        try (PreparedStatement dn = c.prepareStatement(
                		                "INSERT INTO delivery_notifications " +
                		                "(user_id, title, message, type, is_read, created_at) " +
                		                "VALUES (?, ?, ?, 'SLOT_BLOCKED', 0, NOW())")) {
                		            dn.setInt(1, staffId);
                		            dn.setString(2, "🚫 Your Slot Has Been Blocked");
                		            dn.setString(3, "Booking #" + bookingId + " is BLOCKED due to a break of " +
                		                            breakMin + " minutes (limit: 10 min). " +
                		                            "You are not eligible for the ₹50 bonus for this slot.");
                		            dn.executeUpdate();
                		        } catch (Exception ignored) {}

                		        System.out.println("[SlotDAO] Slot BLOCKED notification sent — staffId=" + staffId +
                		            " bookingId=" + bookingId + " breakMin=" + breakMin);
                		    }
                		}
               }
           }
       }
   }

   /**
    * Mark all of today's BOOKED/ACTIVE bookings as COMPLETED when their slot window ends.
    * Call on dashboard load / slot transition.
    */
   public void completeExpiredSlots(int staffId) throws SQLException {
	    String sql =
	        "UPDATE staff_slot_bookings ssb " +
	        "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
	        "SET ssb.status = 'COMPLETED' " +
	        "WHERE ssb.staff_id = ? AND ssb.booking_date = CURDATE() " +
	        "  AND ssb.status IN ('BOOKED','ACTIVE','BLOCKED') " +
	        "  AND ds.end_time <= CURTIME()";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, staffId);
           ps.executeUpdate();
       }
   }
   /**
    * Returns true if the staff member has a BOOKED or ACTIVE booking
    * for the current time window (i.e., a slot is happening right now).
    * Used to gate the Go Online button.
    */
   public boolean hasActiveSlotBooking(int staffId) throws SQLException {
       String sql =
           "SELECT COUNT(*) FROM staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "WHERE ssb.staff_id = ? " +
           "  AND ssb.booking_date = CURDATE() " +
           "  AND ds.start_time <= CURTIME() " +
           "  AND ds.end_time > CURTIME() " +
           "  AND ssb.status IN ('BOOKED','ACTIVE')";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, staffId);
           try (ResultSet rs = ps.executeQuery()) {
               return rs.next() && rs.getInt(1) > 0;
           }
       }
   }
   // ─────────────────────────────────────────────────────────────────────
   //  ADMIN — cross-staff overview
   // ─────────────────────────────────────────────────────────────────────

   /**
    * For admin/staff: all 12 slots for a date with aggregate stats.
    * Joins users table (role = 'delivery_staff') for names.
    */
   public List<Map<String, Object>> getAdminSlotOverview(LocalDate date) throws SQLException {
       String sql =
           "SELECT ds.slot_id, ds.slot_number, ds.label, " +
           "       ds.start_time, ds.end_time, " +
           "       COUNT(ssb.booking_id)                                              AS staffCount, " +
           "       COALESCE(SUM(ssb.deliveries_done), 0)                              AS deliveriesTotal, " +
           "       COALESCE(SUM(CASE WHEN ssb.bonus_paid = 1 THEN 50 ELSE 0 END), 0) AS bonusTotal, " +
           "       GROUP_CONCAT(CONCAT(u.first_name, ' ', u.last_name) " +
           "                    ORDER BY u.first_name SEPARATOR ', ')                 AS staffNames " +
           "FROM delivery_slots ds " +
           "LEFT JOIN staff_slot_bookings ssb " +
           "       ON ssb.slot_id = ds.slot_id " +
           "      AND ssb.booking_date = ? " +
           "      AND ssb.status NOT IN ('CANCELLED') " +
           "LEFT JOIN users u " +
           "       ON u.id = ssb.staff_id " +
           "      AND u.role = 'delivery_staff' " +
           "GROUP BY ds.slot_id, ds.slot_number, ds.label, ds.start_time, ds.end_time " +
           "ORDER BY ds.slot_number";

       List<Map<String, Object>> results = new ArrayList<>();
       try (Connection conn = DBConnection.getConnection();
            PreparedStatement ps = conn.prepareStatement(sql)) {
           ps.setDate(1, java.sql.Date.valueOf(date));
           try (ResultSet rs = ps.executeQuery()) {
               while (rs.next()) {
                   Map<String, Object> row = new LinkedHashMap<>();
                   row.put("slotId",          rs.getInt("slot_id"));
                   row.put("slotNumber",      rs.getInt("slot_number"));
                   row.put("label",           rs.getString("label"));
                   row.put("startTime",       rs.getTime("start_time").toLocalTime());
                   row.put("endTime",         rs.getTime("end_time").toLocalTime());
                   row.put("staffCount",      rs.getInt("staffCount"));
                   row.put("deliveriesTotal", rs.getInt("deliveriesTotal"));
                   row.put("bonusTotal",      rs.getInt("bonusTotal"));
                   row.put("staffNames",      rs.getString("staffNames"));
                   results.add(row);
               }
           }
       }
       return results;
   }

   // ─────────────────────────────────────────────────────────────────────
   //  BONUS — private
   // ─────────────────────────────────────────────────────────────────────

   /**
    * Credit Rs.50 bonus to the user's wallet and record the payout.
    * Updates users.wallet_balance (delivery staff row in users table).
    * Private — always called inside a transaction managed by the caller.
    */
   private void awardBonus(int staffId, int bookingId, int deliveries, Connection conn)
	        throws SQLException {

	    // 1. Get current wallet balance using the SAME conn (already in transaction)
	    double currentBalance = 0;
	    String balFetchSql = "SELECT wallet_balance FROM users WHERE id = ? AND role = 'delivery_staff' FOR UPDATE";
	    try (PreparedStatement ps = conn.prepareStatement(balFetchSql)) {
	        ps.setInt(1, staffId);
	        try (ResultSet rs = ps.executeQuery()) {
	            if (rs.next()) currentBalance = rs.getDouble("wallet_balance");
	        }
	    }
	    double balanceAfter = currentBalance + 50.00;

	    // 2. Update wallet_balance in users table FIRST
	    String balSql =
	        "UPDATE users " +
	        "SET wallet_balance = wallet_balance + 50.00 " +
	        "WHERE id = ? AND role = 'delivery_staff'";
	    try (PreparedStatement ps = conn.prepareStatement(balSql)) {
	        ps.setInt(1, staffId);
	        int rows = ps.executeUpdate();
	        if (rows == 0) throw new SQLException(
	            "No delivery_staff user found for staffId=" + staffId + 
	            " — wallet not credited");
	    }

	    // 3. Insert wallet transaction record
	    String walletSql =
	        "INSERT INTO staff_wallet_transactions " +
	        "(staff_id, txn_type, amount, balance_after, reference_id, note, created_at) " +
	        "VALUES (?, 'MANUAL_CREDIT', 50.00, ?, ?, " +
	        "CONCAT('Slot bonus - ', ?, ' deliveries completed (booking #', ?, ')'), NOW())";
	    int walletTxnId = -1;
	    try (PreparedStatement ps = conn.prepareStatement(walletSql, Statement.RETURN_GENERATED_KEYS)) {
	        ps.setInt(1, staffId);
	        ps.setDouble(2, balanceAfter);
	        ps.setInt(3, bookingId);
	        ps.setInt(4, deliveries);
	        ps.setInt(5, bookingId);
	        ps.executeUpdate();
	        try (ResultSet gk = ps.getGeneratedKeys()) {
	            if (gk.next()) walletTxnId = gk.getInt(1);
	        }
	    }

	 // 4. Bonus audit trail in slot_bonus_payouts
	    String payoutSql =
	        "INSERT IGNORE INTO slot_bonus_payouts " +
	        "(booking_id, staff_id, slot_id, payout_date, amount, deliveries, wallet_txn_id) " +
	        "SELECT ?, ?, slot_id, booking_date, 50.00, ?, ? " +
	        "FROM staff_slot_bookings WHERE booking_id = ?";
	    try (PreparedStatement ps = conn.prepareStatement(payoutSql)) {
	        ps.setInt(1, bookingId);
	        ps.setInt(2, staffId);
	        ps.setInt(3, deliveries);
	        ps.setInt(4, walletTxnId);
	        ps.setInt(5, bookingId);
	        ps.executeUpdate();
	    }

	    // 5. Idempotency flag — prevents any double-credit ever
	    String flagSql = "UPDATE staff_slot_bookings SET bonus_paid = 1 WHERE booking_id = ?";
	    try (PreparedStatement ps = conn.prepareStatement(flagSql)) {
	        ps.setInt(1, bookingId);
	        ps.executeUpdate();
	    }
	 // Step 6 — Email the staff member
	    try {
	        String staffEmail = null, staffFirstName = null;
	        try (PreparedStatement ep = conn.prepareStatement(
	                "SELECT email, first_name FROM users WHERE id=?")) {
	            ep.setInt(1, staffId);
	            java.sql.ResultSet er = ep.executeQuery();
	            if (er.next()) {
	                staffEmail     = er.getString("email");
	                staffFirstName = er.getString("first_name");
	            }
	        }
	        if (staffEmail != null) {
	            // Re-fetch new wallet balance (already updated in step 2)
	            double newBal = 0;
	            try (PreparedStatement bp = conn.prepareStatement(
	                    "SELECT wallet_balance FROM users WHERE id=?")) {
	                bp.setInt(1, staffId);
	                java.sql.ResultSet br = bp.executeQuery();
	                if (br.next()) newBal = br.getDouble("wallet_balance");
	            }
	            final String fe = staffEmail, fn = staffFirstName;
	            final int bid = bookingId, del = deliveries;
	            final java.math.BigDecimal nb = java.math.BigDecimal.valueOf(newBal);
	            new Thread(() ->
	                com.sibs.dao.EmailService.sendSlotBonusNotification(fe, fn, bid, del, nb)
	            ).start();
	        }
	    } catch (Exception ignored) {}
	}
   // ─────────────────────────────────────────────────────────────────────
   //  Helpers
   // ─────────────────────────────────────────────────────────────────────

   private LocalTime getSlotStartTime(int slotId) throws SQLException {
       String sql = "SELECT start_time FROM delivery_slots WHERE slot_id = ?";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, slotId);
           try (ResultSet rs = ps.executeQuery()) {
               return rs.next() ? rs.getTime("start_time").toLocalTime() : null;
           }
       }
   }
   /**
    * Returns the end time of the current active slot booking for this staff,
    * or null if no active slot right now.
    */
   public LocalTime getActiveSlotEndTime(int staffId) throws SQLException {
       String sql =
           "SELECT ds.end_time " +
           "FROM staff_slot_bookings ssb " +
           "JOIN delivery_slots ds ON ds.slot_id = ssb.slot_id " +
           "WHERE ssb.staff_id = ? " +
           "  AND ssb.booking_date = CURDATE() " +
           "  AND ds.start_time <= CURTIME() " +
           "  AND ds.end_time > CURTIME() " +
           "  AND ssb.status IN ('BOOKED','ACTIVE') " +
           "LIMIT 1";
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, staffId);
           try (ResultSet rs = ps.executeQuery()) {
               return rs.next() ? rs.getTime("end_time").toLocalTime() : null;
           }
       }
   }
   private int getBreakMinutesInWindow(int staffId, Timestamp slotStart, Timestamp slotEnd,
                                        Connection conn) throws SQLException {
       String sql =
           "SELECT COALESCE(SUM(" +
           "  TIMESTAMPDIFF(MINUTE, " +
           "    GREATEST(bl.break_start, ?), " +
           "    LEAST(COALESCE(bl.break_end, NOW()), ?) " +
           "  )), 0) AS break_min " +
           "FROM break_logs bl " +
           "WHERE bl.staff_id = ? " +
           "  AND bl.break_start < ? " +
           "  AND COALESCE(bl.break_end, NOW()) > ?";
       try (PreparedStatement ps = conn.prepareStatement(sql)) {
           ps.setTimestamp(1, slotStart);
           ps.setTimestamp(2, slotEnd);
           ps.setInt(3, staffId);
           ps.setTimestamp(4, slotEnd);
           ps.setTimestamp(5, slotStart);
           try (ResultSet rs = ps.executeQuery()) {
               return rs.next() ? rs.getInt("break_min") : 0;
           }
       }
   }
   /**
    * Per-staff booking detail for every slot on a given date.
    * Used by admin overview to render per-staff Credit Bonus buttons.
    * Returns: slotId, staffId, staffName, bookingId, deliveriesDone, bonusPaid, status
    */
   public List<Map<String, Object>> getAdminSlotStaffDetail(LocalDate date) throws SQLException {
       String sql =
           "SELECT ssb.slot_id, ssb.staff_id, ssb.booking_id, " +
           "       ssb.deliveries_done, ssb.bonus_paid, ssb.status, " +
           "       CONCAT(u.first_name, ' ', u.last_name) AS staff_name " +
           "FROM staff_slot_bookings ssb " +
           "JOIN users u ON u.id = ssb.staff_id AND u.role = 'delivery_staff' " +
           "WHERE ssb.booking_date = ? " +
           "  AND ssb.status NOT IN ('CANCELLED') " +
           "ORDER BY ssb.slot_id, u.first_name";

       List<Map<String, Object>> results = new ArrayList<>();
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setDate(1, Date.valueOf(date));
           try (ResultSet rs = ps.executeQuery()) {
               while (rs.next()) {
                   Map<String, Object> row = new LinkedHashMap<>();
                   row.put("slotId",        rs.getInt("slot_id"));
                   row.put("staffId",       rs.getInt("staff_id"));
                   row.put("bookingId",     rs.getInt("booking_id"));
                   row.put("staffName",     rs.getString("staff_name"));
                   row.put("deliveriesDone", rs.getInt("deliveries_done"));
                   row.put("bonusPaid",     rs.getBoolean("bonus_paid"));
                   row.put("status",        rs.getString("status"));
                   results.add(row);
               }
           }
       }
       return results;
   }

   /**
    * Credit ₹50 bonus for one specific booking — called from the admin
    * "Credit Bonus" button per staff member in the slot overview.
    *
    * Guards:
    *   • booking must exist and belong to staffId
    *   • bonus_paid must still be 0 (idempotent — won't double-credit)
    *
    * @return true if bonus was credited, false if already paid or not found
    */
   public boolean creditBonusForBooking(int bookingId, int staffId) throws SQLException {
	    String checkSql =
	        "SELECT booking_id, deliveries_done, bonus_paid " +
	        "FROM staff_slot_bookings " +
	        "WHERE booking_id = ? AND staff_id = ? AND status NOT IN ('CANCELLED') " +
	        "LIMIT 1";

	    try (Connection c = DBConnection.getConnection()) {
	        int deliveries;
	        try (PreparedStatement ps = c.prepareStatement(checkSql)) {
	            ps.setInt(1, bookingId);
	            ps.setInt(2, staffId);
	            try (ResultSet rs = ps.executeQuery()) {
	                if (!rs.next()) return false;
	                if (rs.getBoolean("bonus_paid")) return false; // already paid — idempotent
	                deliveries = rs.getInt("deliveries_done");
	            }
	        }

	        // No deliveries >= 5 guard here — admin is manually overriding
	        c.setAutoCommit(false);
	        try {
	            awardBonus(staffId, bookingId, deliveries, c);
	            c.commit();
	            return true;
	        } catch (SQLException e) {
	            c.rollback();
	            throw e;
	        } finally {
	            c.setAutoCommit(true);
	        }
	    }
	}
   private List<Map<String, Object>> fetchBookings(String sql, int staffId) throws SQLException {
       List<Map<String, Object>> list = new ArrayList<>();
       try (Connection c = DBConnection.getConnection();
            PreparedStatement ps = c.prepareStatement(sql)) {
           ps.setInt(1, staffId);
           try (ResultSet rs = ps.executeQuery()) {
               while (rs.next()) {
                   Map<String, Object> m = new LinkedHashMap<>();
                   m.put("bookingId",      rs.getInt("booking_id"));
                   m.put("slotId",         rs.getInt("slot_id"));
                   m.put("bookingDate",    rs.getDate("booking_date").toLocalDate());
                   m.put("status",         rs.getString("status"));
                   m.put("deliveriesDone", rs.getInt("deliveries_done"));
                   m.put("bonusPaid",      rs.getBoolean("bonus_paid"));
                   m.put("breakMinutes",   rs.getInt("break_minutes"));
                   m.put("label",          rs.getString("label"));
                   m.put("startTime",      rs.getTime("start_time").toLocalTime());
                   m.put("endTime",        rs.getTime("end_time").toLocalTime());
                   list.add(m);
               }
           }
       }
       return list;
   }
}
