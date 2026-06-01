package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;

import java.io.IOException;
import java.io.PrintWriter;
import java.sql.*;

/**
 * CustomerNotificationsServlet
 * Mapped:  /customerNotifications
 *
 * GET  ?action=list        → JSON list of notifications (latest 50)
 * GET  ?action=count       → JSON { unreadCount: N }
 * POST ?action=markRead&id=X      → mark one read
 * POST ?action=markAllRead        → mark all read for this customer
 */
@WebServlet("/customerNotifications")
public class CustomerNotificationsServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        resp.setContentType("application/json;charset=UTF-8");
        resp.setHeader("Cache-Control", "no-cache");

        Integer customerId = getCustomerId(req, resp);
        if (customerId == null) return;

        String action = nvl(req.getParameter("action"), "list");
        PrintWriter out = resp.getWriter();

        switch (action) {
            case "count":
                out.print(handleCount(customerId));
                break;
            case "list":
            default:
                out.print(handleList(customerId));
                break;
        }
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        resp.setContentType("application/json;charset=UTF-8");
        resp.setHeader("Cache-Control", "no-cache");

        Integer customerId = getCustomerId(req, resp);
        if (customerId == null) return;

        String action = nvl(req.getParameter("action"), "");
        PrintWriter out = resp.getWriter();

        switch (action) {
            case "markRead":
                out.print(handleMarkRead(req, customerId));
                break;
            case "markAllRead":
                out.print(handleMarkAllRead(customerId));
                break;
            default:
                out.print("{\"success\":false,\"message\":\"Unknown action\"}");
        }
    }

    /* ── GET: list (latest 50) ── */
    private String handleList(int customerId) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT id, title, message, type, is_read, created_at, " +
                 "CASE " +
                 "  WHEN created_at >= NOW() - INTERVAL 1 MINUTE  THEN 'Just now' " +
                 "  WHEN created_at >= NOW() - INTERVAL 1 HOUR    THEN CONCAT(TIMESTAMPDIFF(MINUTE,created_at,NOW()),' min ago') " +
                 "  WHEN created_at >= NOW() - INTERVAL 24 HOUR   THEN CONCAT(TIMESTAMPDIFF(HOUR,  created_at,NOW()),' hr ago') " +
                 "  WHEN created_at >= NOW() - INTERVAL 7 DAY     THEN CONCAT(TIMESTAMPDIFF(DAY,   created_at,NOW()),' days ago') " +
                 "  ELSE DATE_FORMAT(created_at,'%d %b %Y') " +
                 "END AS time_ago " +
                 "FROM customer_notifications " +
                 "WHERE user_id=? " +
                 "ORDER BY created_at DESC LIMIT 50")) {

            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();

            int unread = 0;
            StringBuilder sb = new StringBuilder("{\"success\":true,\"notifications\":[");
            boolean first = true;

            while (rs.next()) {
                if (!first) sb.append(',');
                first = false;
                boolean isRead = rs.getInt("is_read") == 1;
                if (!isRead) unread++;
                sb.append('{')
                  .append("\"id\":").append(rs.getInt("id")).append(',')
                  .append("\"title\":\"").append(escJ(rs.getString("title"))).append("\",")
                  .append("\"message\":\"").append(escJ(rs.getString("message"))).append("\",")
                  .append("\"type\":\"").append(escJ(nvl(rs.getString("type"),""))).append("\",")
                  .append("\"is_read\":").append(isRead).append(',')
                  .append("\"time_ago\":\"").append(escJ(nvl(rs.getString("time_ago"),""))).append('"')
                  .append('}');
            }
            sb.append("],\"unreadCount\":").append(unread).append('}');
            return sb.toString();

        } catch (SQLException e) {
            // table might not exist — return empty gracefully
            if (e.getMessage() != null && e.getMessage().toLowerCase().contains("doesn't exist")) {
                return "{\"success\":true,\"notifications\":[],\"unreadCount\":0}";
            }
            return "{\"success\":false,\"message\":\"" + escJ(e.getMessage()) + "\"}";
        } catch (Exception e) {
            return "{\"success\":false,\"message\":\"" + escJ(e.getMessage()) + "\"}";
        }
    }

    /* ── GET: count unread ── */
    private String handleCount(int customerId) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "SELECT COUNT(*) FROM customer_notifications WHERE user_id=? AND is_read=0")) {
            ps.setInt(1, customerId);
            ResultSet rs = ps.executeQuery();
            int cnt = rs.next() ? rs.getInt(1) : 0;
            return "{\"success\":true,\"unreadCount\":" + cnt + "}";
        } catch (SQLException e) {
            if (e.getMessage() != null && e.getMessage().toLowerCase().contains("doesn't exist")) {
                return "{\"success\":true,\"unreadCount\":0}";
            }
            return "{\"success\":false,\"unreadCount\":0}";
        } catch (Exception e) {
            return "{\"success\":false,\"unreadCount\":0}";
        }
    }

    /* ── POST: mark one notification read ── */
    private String handleMarkRead(HttpServletRequest req, int customerId) {
        String idStr = req.getParameter("id");
        if (idStr == null || idStr.trim().isEmpty())
            return "{\"success\":false,\"message\":\"id required\"}";
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "UPDATE customer_notifications SET is_read=1 WHERE id=? AND user_id=?")) {
            ps.setInt(1, Integer.parseInt(idStr.trim()));
            ps.setInt(2, customerId);
            ps.executeUpdate();
            return "{\"success\":true}";
        } catch (Exception e) {
            return "{\"success\":false,\"message\":\"" + escJ(e.getMessage()) + "\"}";
        }
    }
    /* ── POST: mark ALL notifications read ── */
    private String handleMarkAllRead(int customerId) {
        try (Connection conn = DBConnection.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                 "UPDATE customer_notifications SET is_read=1 WHERE user_id=? AND is_read=0")) {
            ps.setInt(1, customerId);
            ps.executeUpdate();
            return "{\"success\":true}";
        } catch (Exception e) {
            return "{\"success\":false,\"message\":\"" + escJ(e.getMessage()) + "\"}";
        }
    }
    /* ── Auth helper ── */
    private Integer getCustomerId(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        HttpSession session = req.getSession(false);
        if (session == null) { resp.setStatus(401); resp.getWriter().print("{\"success\":false,\"message\":\"Not logged in\"}"); return null; }
        Object cid = session.getAttribute("customerId");
        if (cid == null) cid = session.getAttribute("userId");
        if (cid == null) { resp.setStatus(401); resp.getWriter().print("{\"success\":false,\"message\":\"Not logged in\"}"); return null; }
        try { return Integer.parseInt(cid.toString()); }
        catch (Exception e) { resp.setStatus(400); resp.getWriter().print("{\"success\":false,\"message\":\"Bad session\"}"); return null; }
    }

    private String escJ(String s) {
        if (s == null) return "";
        return s.replace("\\","\\\\").replace("\"","\\\"")
                .replace("\n","\\n").replace("\r","\\r").replace("\t","\\t");
    }
    private String nvl(String s, String def) { return (s == null || s.isEmpty()) ? def : s; }
}
