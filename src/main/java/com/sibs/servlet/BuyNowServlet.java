package com.sibs.servlet;
 
import com.sibs.dao.BillDAO;
import com.sibs.dao.ProductDAO;
import com.sibs.model.CartItem;
import com.sibs.model.Product;
import jakarta.servlet.*;
import jakarta.servlet.http.*;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;
 

public class BuyNowServlet extends HttpServlet {
 
    private final BillDAO    billDAO    = new BillDAO();
    private final ProductDAO productDAO = new ProductDAO();
 
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
 
        HttpSession session = req.getSession(false);
        if (session == null || session.getAttribute("customerId") == null) {
            resp.sendRedirect("login.jsp?msg=session_expired");
            return;
        }
 
        int    customerId    = (Integer) session.getAttribute("customerId");
        String customerName  = (String)  session.getAttribute("fullName");
        String customerPhone = (String)  session.getAttribute("phone");
 
        // ── Parse params ──
        int productId = 0;
        int qty       = 1;
        try { productId = Integer.parseInt(req.getParameter("productId")); } catch (Exception ignored) {}
        try { qty       = Integer.parseInt(req.getParameter("qty"));       } catch (Exception ignored) {}
        if (qty < 1) qty = 1;
 
        String paymentMethod = req.getParameter("paymentMode");
        if (paymentMethod == null || paymentMethod.isBlank()) paymentMethod = "Cash";
 
        if (productId == 0) {
            resp.sendRedirect("customerDashboard.jsp?tab=products&msg=error");
            return;
        }
 
        // ── Load product ──
        Product p = productDAO.getProductById(productId);
        if (p == null) {
            resp.sendRedirect("customerDashboard.jsp?tab=products&msg=error");
            return;
        }
 
        double finalPrice = p.getPrice() - (p.getPrice() * p.getDiscount() / 100.0);
 
        CartItem ci = new CartItem();
        ci.setProductId(productId);
        ci.setProductName(p.getProductName());
        ci.setPrice(finalPrice);
        ci.setQty(qty);
        ci.setGstPercent(p.getGstPercent());
        
        if (p.getImagePath() != null) ci.setImagePath(p.getImagePath());
 
        List<CartItem> items = new ArrayList<>();
        items.add(ci);
 
        // ── Create bill ──
        int billId = billDAO.createBillFromCart(
                customerId, customerName, customerPhone,
                paymentMethod, items, null);
 
        if (billId == -2) {
            resp.sendRedirect("customerDashboard.jsp?tab=products&msg=stock_error");
        } else if (billId < 0) {
            resp.sendRedirect("customerDashboard.jsp?tab=products&msg=bill_error");
        } else {
            resp.sendRedirect("billReceipt.jsp?billId=" + billId);
        }
    }
}