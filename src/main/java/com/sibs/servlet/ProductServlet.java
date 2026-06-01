package com.sibs.servlet;

import java.io.*;
import com.sibs.dao.ProductDAO;
import com.sibs.model.Product;

import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.MultipartConfig;
import jakarta.servlet.http.*;
import com.sibs.dao.StaffNotificationHelper;

@MultipartConfig(
    fileSizeThreshold = 1024 * 1024,
    maxFileSize = 1024 * 1024 * 5
)
public class ProductServlet extends HttpServlet {

    private ProductDAO dao = new ProductDAO();

    // ── Match this to getLowStockProducts() threshold in ProductDAO ──
    private static final int LOW_STOCK_THRESHOLD = 10;

    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {

        String action = request.getParameter("action");

        try {
            if ("add".equals(action) || "update".equals(action)) {

                // ───────── TEXT DATA ─────────
                String name     = request.getParameter("name");
                double price    = Double.parseDouble(request.getParameter("price"));
                double qty      = Double.parseDouble(request.getParameter("quantity"));
                String cat      = request.getParameter("category");
                String unit     = request.getParameter("unit");
                double gst_percent = 0;

                if (request.getParameter("gst_percent") != null &&
                    !request.getParameter("gst_percent").isEmpty()) {
                    gst_percent = Double.parseDouble(request.getParameter("gst_percent"));
                }

                double discount = 0;
                if (request.getParameter("discount") != null &&
                    !request.getParameter("discount").isEmpty()) {
                    discount = Double.parseDouble(request.getParameter("discount"));
                }

                // ───────── FILE UPLOAD ─────────
                Part filePart = request.getPart("image");
                String fileName;

                if (filePart != null && filePart.getSize() > 0) {
                    fileName = System.currentTimeMillis() + "_" +
                               filePart.getSubmittedFileName();

                    String uploadPath = getServletContext().getRealPath("") +
                            File.separator + "uploads" + File.separator + "food";

                    File uploadDir = new File(uploadPath);
                    if (!uploadDir.exists()) uploadDir.mkdirs();

                    filePart.write(uploadPath + File.separator + fileName);
                } else {
                    fileName = request.getParameter("existingImage");
                }

                // ───────── ADD PRODUCT ─────────
                if ("add".equals(action)) {

                    if (dao.isProductExists(name)) {
                        response.sendRedirect("addProduct.jsp?error=duplicate");
                        return;
                    }

                    Product p = new Product(0, name, price, qty, cat, unit, fileName, discount, gst_percent);
                    dao.addProduct(p);

                    // ── LOW STOCK CHECK after add ────────────────────
                    checkAndNotifyLowStock(name, (int) qty);
                    // ─────────────────────────────────────────────────
                }

                // ───────── UPDATE PRODUCT ─────────
                else if ("update".equals(action)) {

                    int id = Integer.parseInt(request.getParameter("id"));
                    Product p = new Product(id, name, price, qty, cat, unit, fileName, discount, gst_percent);
                    dao.updateProduct(p);

                    // ── LOW STOCK CHECK after update ─────────────────
                    checkAndNotifyLowStock(name, (int) qty);
                    // ─────────────────────────────────────────────────
                }

                response.sendRedirect("viewProducts.jsp");
            }

        } catch (Exception e) {
            e.printStackTrace();
            throw new ServletException(e);
        }
    }

    // ───────── GET METHODS (EDIT + DELETE) ─────────
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {

        String action = request.getParameter("action");

        if (action == null) {
            response.sendRedirect("viewProducts.jsp");
            return;
        }

        try {
            if ("delete".equals(action)) {
                int id = Integer.parseInt(request.getParameter("id"));
                dao.deleteProduct(id);
                response.sendRedirect("viewProducts.jsp");
            }

            else if ("edit".equals(action)) {
                int id = Integer.parseInt(request.getParameter("id"));
                Product existingProduct = dao.getProductById(id);

                if (existingProduct != null) {
                    request.setAttribute("product", existingProduct);
                    request.getRequestDispatcher("editProduct.jsp").forward(request, response);
                } else {
                    response.sendRedirect("viewProducts.jsp?error=notfound");
                }
            }

        } catch (Exception e) {
            e.printStackTrace();
            throw new ServletException("Error processing product action", e);
        }
    }

    // ── Notify admin if stock is at or below threshold ────────────────
    private void checkAndNotifyLowStock(String productName, int newQty) {
        if (newQty <= LOW_STOCK_THRESHOLD) {
            StaffNotificationHelper.pushLowStockToAdmin(productName, newQty);
        }
    }
}