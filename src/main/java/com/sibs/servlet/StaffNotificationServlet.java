package com.sibs.servlet;

import com.sibs.dao.DBConnection;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.*;
import java.io.*;
import java.sql.*;

@WebServlet("/staffNotifications")
public class StaffNotificationServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        resp.setContentType("application/json;charset=UTF-8");
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            resp.getWriter().write("{\"success\":false,\"message\":\"Not logged in\"}");
            return;
        }
        int userId = (Integer) session.getAttribute("userId");
        String action = req.getParameter("action");
        if ("count".equals(action)) {
            getUnreadCount(resp, userId);
        } else {
            getNotifications(req, resp, userId);
        }
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws IOException {
        resp.setContentType("application/json;charset=UTF-8");
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            resp.getWriter().write("{\"success\":false}"); return;
        }
        int userId = (Integer) session.getAttribute("userId");
        String action = req.getParameter("action");
        if ("markRead".equals(action)) {
            String idParam = req.getParameter("id");
            if ("all".equals(idParam)) markAllRead(resp, userId);
            else markOneRead(resp, userId, Integer.parseInt(idParam));
        }
    }

    private void getNotifications(HttpServletRequest req, HttpServletResponse resp, int userId)
            throws IOException {
        String typeFilter = req.getParameter("type");
        StringBuilder sb = new StringBuilder("{\"success\":true,\"notifications\":[");
        String sql =
            "SELECT id, notif_type, title, meta, is_read, created_at " +
            "FROM staff_notifications " +
            "WHERE (staff_id = ? OR staff_id IS NULL) " +
            (typeFilter != null && !typeFilter.isBlank() && !"all".equals(typeFilter)
                ? "AND notif_type = ? " : "") +
            "ORDER BY created_at DESC LIMIT 50";
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, userId);
            if (typeFilter != null && !typeFilter.isBlank() && !"all".equals(typeFilter))
                ps.setString(2, typeFilter);
            ResultSet rs = ps.executeQuery();
            boolean first = true;
            while (rs.next()) {
                if (!first) sb.append(",");
                first = false;
                String title = rs.getString("title").replace("\\","\\\\").replace("\"","\\\"");
                String meta  = rs.getString("meta");
                if (meta == null) meta = "";
                else meta = meta.replace("\\","\\\\").replace("\"","\\\"");
                sb.append("{")
                  .append("\"id\":").append(rs.getInt("id")).append(",")
                  .append("\"type\":\"").append(rs.getString("notif_type")).append("\",")
                  .append("\"title\":\"").append(title).append("\",")
                  .append("\"meta\":\"").append(meta).append("\",")
                  .append("\"unread\":").append(rs.getInt("is_read") == 0).append(",")
                  .append("\"time\":\"").append(rs.getTimestamp("created_at")).append("\"")
                  .append("}");
            }
        } catch (SQLException e) { e.printStackTrace(); }
        sb.append("]}");
        resp.getWriter().write(sb.toString());
    }

    private void getUnreadCount(HttpServletResponse resp, int userId) throws IOException {
        int count = 0;
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(
                 "SELECT COUNT(*) FROM staff_notifications " +
                 "WHERE (staff_id=? OR staff_id IS NULL) AND is_read=0")) {
            ps.setInt(1, userId);
            ResultSet rs = ps.executeQuery();
            if (rs.next()) count = rs.getInt(1);
        } catch (SQLException e) { e.printStackTrace(); }
        resp.getWriter().write("{\"count\":" + count + "}");
    }

    private void markOneRead(HttpServletResponse resp, int userId, int notifId)
            throws IOException {
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(
                 "UPDATE staff_notifications SET is_read=1 " +
                 "WHERE id=? AND (staff_id=? OR staff_id IS NULL)")) {
            ps.setInt(1, notifId); ps.setInt(2, userId);
            ps.executeUpdate();
        } catch (SQLException e) { e.printStackTrace(); }
        resp.getWriter().write("{\"success\":true}");
    }

    private void markAllRead(HttpServletResponse resp, int userId) throws IOException {
        try (Connection c = DBConnection.getConnection();
             PreparedStatement ps = c.prepareStatement(
                 "UPDATE staff_notifications SET is_read=1 " +
                 "WHERE (staff_id=? OR staff_id IS NULL) AND is_read=0")) {
            ps.setInt(1, userId);
            ps.executeUpdate();
        } catch (SQLException e) { e.printStackTrace(); }
        resp.getWriter().write("{\"success\":true}");
    }
}