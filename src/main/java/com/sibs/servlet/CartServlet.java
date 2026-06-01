package com.sibs.servlet;
 
import com.sibs.dao.CartDAO;
import jakarta.servlet.*;
import jakarta.servlet.http.*;
import java.io.IOException;
import java.net.URLEncoder;
 
public class CartServlet extends HttpServlet {
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        HttpSession session = req.getSession(false);
 
        // ── Auth guard ────────────────────────────────────────────
        if (session == null || session.getAttribute("customerId") == null) {
            resp.sendRedirect("login.jsp");
            return;
        }
 
        int    customerId = (Integer) session.getAttribute("customerId");
        String action     = req.getParameter("action");
        CartDAO cartDAO   = new CartDAO();
 
        // ── ADD TO CART ───────────────────────────────────────────
        if ("add".equals(action)) {
 
            // Parameters sent by customerDashboard.jsp Add to Cart form:
            //   productId, productName, price, imagePath, qty
            String pidStr = req.getParameter("productId");
            String qtyStr = req.getParameter("qty");
 
            if (pidStr == null || qtyStr == null) {
                // Fallback: some older JSP might send "id","name","image"
                pidStr = req.getParameter("id");
                qtyStr = req.getParameter("qty");
            }
 
            int    productId = Integer.parseInt(pidStr);
            String name      = req.getParameter("productName") != null
                               ? req.getParameter("productName")
                               : req.getParameter("name");
            double price     = Double.parseDouble(req.getParameter("price"));
            String image     = req.getParameter("imagePath") != null
                               ? req.getParameter("imagePath")
                               : req.getParameter("image");
            int    qty       = Integer.parseInt(qtyStr);
 
            String error = cartDAO.addOrUpdate(customerId, productId, name, price, image, qty);
 
            if (error != null) {
                String type = error.startsWith("SOLD_OUT")      ? "sold_out"
                            : error.startsWith("INSUFFICIENT")  ? "insufficient"
                            : error.startsWith("LIMIT")         ? "cart_limit"
                            : "cart_error";
                resp.sendRedirect("customerDashboard.jsp?tab=products&msg=" + type);
                return;
            }
 
            resp.sendRedirect("customerDashboard.jsp?tab=products&msg=added");
 
        // ── REMOVE ────────────────────────────────────────────────
        } else if ("remove".equals(action)) {
 
            int productId = Integer.parseInt(req.getParameter("productId"));
            cartDAO.removeItem(customerId, productId);
            resp.sendRedirect("viewCart.jsp?msg=removed");
         // ── BUY NOW (single item, bypasses cart) ─────────────────
        } else if ("buyNow".equals(action)) {

            String pidStr = req.getParameter("productId");
            String qtyStr = req.getParameter("qty");
            String name   = req.getParameter("productName");
            double price  = Double.parseDouble(req.getParameter("price"));
            String image  = req.getParameter("imagePath");
            int    productId = Integer.parseInt(pidStr);
            int    qty       = Integer.parseInt(qtyStr);

            // Store single-item buy in session — billing servlet will read this
            session.setAttribute("buyNowProductId",   productId);
            session.setAttribute("buyNowProductName", name);
            session.setAttribute("buyNowPrice",       price);
            session.setAttribute("buyNowImagePath",   image);
            session.setAttribute("buyNowQty",         qty);

            // Auto-POST to BillingServlet checkout
            resp.setContentType("text/html");
            resp.getWriter().println(
                "<html><body>" +
                "<form id='f' action='billing' method='post'>" +
                "<input type='hidden' name='action'      value='checkout'>" +
                "<input type='hidden' name='paymentMode' value='Cash'>" +
                "<input type='hidden' name='buyNow'      value='true'>" +
                "</form>" +
                "<script>document.getElementById('f').submit();</script>" +
                "</body></html>"
            );
        // ── UPDATE QTY ────────────────────────────────────────────
        } else if ("update".equals(action)) {
 
            int    productId = Integer.parseInt(req.getParameter("productId"));
            int    newQty    = Integer.parseInt(req.getParameter("qty"));
            String error     = cartDAO.updateQty(customerId, productId, newQty);
 
            if (error != null) {
                try {
                    resp.sendRedirect("viewCart.jsp?msg=" +
                        URLEncoder.encode(error, "UTF-8"));
                } catch (Exception e) {
                    resp.sendRedirect("viewCart.jsp?msg=qty_error");
                }
                return;
            }
            resp.sendRedirect("viewCart.jsp");
 
        // ── CLEAR ─────────────────────────────────────────────────
        } else if ("clear".equals(action)) {
 
            cartDAO.clearCart(customerId);
            resp.sendRedirect("viewCart.jsp?msg=cleared");
 
        } else {
            resp.sendRedirect("customerDashboard.jsp");
        }
    }
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        doPost(req, resp);
    }
}
 