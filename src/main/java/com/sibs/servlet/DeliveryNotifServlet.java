package com.sibs.servlet;
 
import com.sibs.dao.DBConnection;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
 
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.*;
 
/**
 * DeliveryNotifServlet  —  Tomcat 10.1 (jakarta.servlet)
 * Mapped via web.xml:  /deliveryNotif
 *
 * GET  /deliveryNotif?action=list          → last 30 notifications for logged-in staff
 * POST /deliveryNotif?action=markRead&id=5 → mark single notification as read
 * POST /deliveryNotif?action=markRead&id=all → mark ALL as read
 */
public class DeliveryNotifServlet extends HttpServlet {
 
    /* ── GET: fetch notifications ── */
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        resp.setContentType("application/json;charset=UTF-8");
        resp.setHeader("Cache-Control", "no-cache");
        PrintWriter out = resp.getWriter();
 
        Integer staffId = getStaffId(req);
        if (staffId == null) { out.print("{\"success\":false,\"message\":\"Not authenticated\"}"); return; }
 
        String action = nvl(req.getParameter("action"), "list");
 
        if ("list".equals(action)) {
            out.print(fetchNotifications(staffId));
        } else {
            out.print("{\"success\":false,\"message\":\"Unknown action\"}");
        }
    }
 
    /* ── POST: mark read ── */
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        resp.setContentType("application/json;charset=UTF-8");
        resp.setHeader("Cache-Control", "no-cache");
        PrintWriter out = resp.getWriter();
 
        Integer staffId = getStaffId(req);
        if (staffId == null) { out.print("{\"success\":false,\"message\":\"Not authenticated\"}"); return; }
 
        String action = nvl(req.getParameter("action"), "");
 
        if ("markRead".equals(action)) {
            out.print(markRead(req, staffId));
        } else {
            out.print("{\"success\":false,\"message\":\"Unknown action\"}");
        }
    }
 
    /* ═══════════════════════════════════════════
       FETCH last 30 notifications
    ═══════════════════════════════════════════ */
    private String fetchNotifications(int staffId) {
        StringBuilder sb = new StringBuilder("{\"success\":true,\"items\":[");
        boolean first = true;
        int unreadCount = 0;
 
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT id, title, message, type, is_read, " +
                 "DATE_FORMAT(created_at, '%d %b, %h:%i %p') AS time_fmt " +
                 "FROM delivery_notifications " +
                 "WHERE user_id = ? " +
                 "ORDER BY created_at DESC LIMIT 30")) {
 
            ps.setInt(1, staffId);
            ResultSet rs = ps.executeQuery();
 
            while (rs.next()) {
                if (!first) sb.append(',');
                first = false;
 
                int isRead = rs.getInt("is_read");
                if (isRead == 0) unreadCount++;
 
                String title   = escJ(nvl(rs.getString("title"),   ""));
                String message = escJ(nvl(rs.getString("message"), ""));
                String type    = escJ(nvl(rs.getString("type"),    ""));
                String time    = escJ(nvl(rs.getString("time_fmt"),""));
 
                sb.append("{")
                  .append("\"id\":").append(rs.getInt("id")).append(",")
                  .append("\"title\":\"").append(title).append("\",")
                  .append("\"message\":\"").append(message).append("\",")
                  .append("\"type\":\"").append(type).append("\",")
                  .append("\"is_read\":").append(isRead).append(",")
                  .append("\"time\":\"").append(time).append("\"")
                  .append("}");
            }
 
        } catch (Exception e) {
            return "{\"success\":false,\"message\":\"DB error: " + escJ(e.getMessage()) + "\"}";
        }
 
        sb.append("],\"unread\":").append(unreadCount).append("}");
        return sb.toString();
    }
 
    /* ═══════════════════════════════════════════
       MARK READ  (single id or "all")
    ═══════════════════════════════════════════ */
    private String markRead(HttpServletRequest req, int staffId) {
        String idParam = nvl(req.getParameter("id"), "").trim();
        if (idParam.isEmpty()) return "{\"success\":false,\"message\":\"id is required\"}";
 
        try (Connection conn = DBConnection.getConnection()) {
 
            if ("all".equalsIgnoreCase(idParam)) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE delivery_notifications SET is_read=1 WHERE user_id=?")) {
                    ps.setInt(1, staffId);
                    ps.executeUpdate();
                }
                return "{\"success\":true,\"message\":\"All marked as read\"}";
 
            } else {
                int notifId = Integer.parseInt(idParam);
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE delivery_notifications SET is_read=1 WHERE id=? AND user_id=?")) {
                    ps.setInt(1, notifId);
                    ps.setInt(2, staffId);
                    ps.executeUpdate();
                }
                return "{\"success\":true,\"message\":\"Marked as read\"}";
            }
 
        } catch (NumberFormatException e) {
            return "{\"success\":false,\"message\":\"Invalid id\"}";
        } catch (Exception e) {
            return "{\"success\":false,\"message\":\"DB error: " + escJ(e.getMessage()) + "\"}";
        }
    }
 
    /* ═══════════════════════════════════════════
       HELPERS
    ═══════════════════════════════════════════ */
 
    /** Get delivery staff ID from session — supports both key names */
    private Integer getStaffId(HttpServletRequest req) {
        HttpSession session = req.getSession(false);
        if (session == null) return null;
        Object id = session.getAttribute("deliveryStaffId");
        if (id == null) id = session.getAttribute("staffId");
        if (id instanceof Integer) return (Integer) id;
        return null;
    }
 
    private String escJ(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\")
                .replace("\"", "\\\"")
                .replace("\n", "\\n")
                .replace("\r", "\\r")
                .replace("\t", "\\t");
    }
 
    private String nvl(String s, String def) {
        return (s == null || s.trim().isEmpty()) ? def : s;
    }
}