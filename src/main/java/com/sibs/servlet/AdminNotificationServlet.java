package com.sibs.servlet;
 
import com.sibs.dao.AdminNotificationDAO;
import jakarta.servlet.http.*;
import java.io.*;
import java.sql.Timestamp;
import java.text.SimpleDateFormat;
import java.util.*;
 

public class AdminNotificationServlet extends HttpServlet {
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse res) throws IOException {
        process(req, res);
    }
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse res) throws IOException {
        process(req, res);
    }
 
    private void process(HttpServletRequest req, HttpServletResponse res) throws IOException {
        res.setContentType("application/json");
        res.setCharacterEncoding("UTF-8");
        PrintWriter out = res.getWriter();
 
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("userId") == null) {
            out.print("{\"success\":false,\"message\":\"Not authenticated\"}");
            return;
        }
        String role = (String) session.getAttribute("role");
        if (!"admin".equalsIgnoreCase(role)) {
            out.print("{\"success\":false,\"message\":\"Forbidden\"}");
            return;
        }
 
        String action = req.getParameter("action");
        if (action == null) action = "";
 
        switch (action) {
            case "count":
                out.print("{\"count\":" + AdminNotificationDAO.countUnread() + "}");
                break;
 
            case "list":
                renderList(out);
                break;
 
            case "markAllRead":
                AdminNotificationDAO.markAllRead();
                out.print("{\"success\":true}");
                break;
 
            case "markRead":
                try {
                    int id = Integer.parseInt(req.getParameter("id"));
                    AdminNotificationDAO.markRead(id);
                    out.print("{\"success\":true}");
                } catch (Exception e) {
                    out.print("{\"success\":false,\"message\":\"Invalid id\"}");
                }
                break;
 
            default:
                out.print("{\"success\":false,\"message\":\"Unknown action\"}");
        }
    }
 
    private void renderList(PrintWriter out) {
        List<Map<String, Object>> rows = AdminNotificationDAO.getRecent(50);
        int unread = AdminNotificationDAO.countUnread();
        SimpleDateFormat fmt = new SimpleDateFormat("dd MMM, hh:mm a");
 
        StringBuilder sb = new StringBuilder();
        sb.append("{\"success\":true,\"unread\":").append(unread).append(",\"notifications\":[");
        boolean first = true;
        for (Map<String, Object> r : rows) {
            if (!first) sb.append(",");
            first = false;
 
            String ts = r.get("created_at") != null
                    ? fmt.format((Timestamp) r.get("created_at")) : "";
 
            sb.append("{")
              .append("\"id\":").append(r.get("notif_id")).append(",")
              .append("\"type\":\"").append(esc((String) r.get("notif_type"))).append("\",")
              .append("\"title\":\"").append(esc((String) r.get("title"))).append("\",")
              .append("\"body\":").append(r.get("body") != null
                      ? "\"" + esc((String) r.get("body")) + "\"" : "null").append(",")
              .append("\"staffId\":").append(r.get("staff_id")).append(",")
              .append("\"staffName\":\"").append(esc((String) r.get("staff_name"))).append("\",")
              .append("\"isRead\":").append(r.get("is_read")).append(",")
              .append("\"time\":\"").append(ts).append("\"")
              .append("}");
        }
        sb.append("]}");
        out.print(sb);
    }
 
    private String esc(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\").replace("\"", "\\\"")
                .replace("\n", " ").replace("\r", "");
    }
}