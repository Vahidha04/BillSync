package com.sibs.servlet;
 
import com.sibs.dao.DeliveryChargeUtil;
import com.sibs.dao.DeliveryChargeUtil.DeliveryInfo;
 
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
 
import org.json.JSONObject;
 
import java.io.IOException;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
 
public class GeocodingServlet extends HttpServlet {
 
    // Nominatim requires a User-Agent header identifying your app
    private static final String USER_AGENT = "SIBS-FoodApp/1.0 (contact@sibs.com)";
 
    // Nominatim rate limit: max 1 request/second — fine for checkout
    private static final String NOMINATIM_URL =
            "https://nominatim.openstreetmap.org/search?format=json&limit=1&q=";
 
    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
     
        System.out.println("GEO DEBUG RAW: city=[" + req.getParameter("city") + "] address=[" + req.getParameter("address") + "]");
        resp.setContentType("application/json;charset=UTF-8");
     
        String city    = req.getParameter("city");
        String address = req.getParameter("address");
     
        // ── Normalize city ────────────────────────────────────────────────────
        if (city != null) city = city.trim().split("\\r?\\n")[0].trim();
        if (city != null && city.contains(",")) {
            String[] cityParts = city.split(",");
            String afterComma = cityParts[1].trim();
            if (afterComma.matches(".*\\d.*") ||
                afterComma.toLowerCase().matches(".*(street|road|nagar|colony|area|lane|marg|bazaar|block|sector).*")) {
                city = cityParts[0].trim();
            }
        }
     
        if (city == null || city.trim().isEmpty()) {
            resp.getWriter().write("{\"success\":false,\"error\":\"City is required\"}");
            return;
        }
 
        // ── FIX 1: Reject city that is actually a house number ────────────────
        // e.g. city="6-9-45/9" — starts with a digit → bad extraction on client side
        if (city.matches("^\\d.*")) {
            resp.getWriter().write("{\"success\":false,\"error\":\"Could not determine city from address\"}");
            return;
        }
     
        System.out.println("GEO DEBUG CLEAN: city=[" + city + "] address=[" + address + "]");
     
        // ── Clean address: collect all meaningful area tokens ─────────────────
        // Handles both single-line (comma-separated) and multi-line addresses.
        // e.g. "4-32-1169,thotlas heights apartment, sainagar,allwyncolony hyderabad, telangana - 500072"
        //
        // KEY FIX: when JS joins address lines with ", " the city name can be
        // glued to the preceding locality token without a comma separator, e.g.
        // "allwyncolony hyderabad" — we strip the city suffix from every token.
        java.util.List<String> areaTokens = new java.util.ArrayList<>();
        if (address != null && !address.trim().isEmpty()) {
            // Split on comma OR newline to get all parts
            String[] parts = address.trim().split("[,\n]");
            for (String part : parts) {
                String p = part.trim();
                if (p.isEmpty()) continue;
 
                // Strip trailing city name if glued by a space
                // e.g. "allwyncolony hyderabad" → "allwyncolony"
                if (city != null && p.toLowerCase().endsWith(" " + city.toLowerCase())) {
                    p = p.substring(0, p.length() - city.length() - 1).trim();
                }
                // Also strip leading city name, e.g. "hyderabad allwyncolony" → "allwyncolony"
                if (city != null && p.toLowerCase().startsWith(city.toLowerCase() + " ")) {
                    p = p.substring(city.length() + 1).trim();
                }
 
                if (p.isEmpty()) continue;
 
                // ── Improved house-number filter ──────────────────────────────
                // catches "6-9-45/9", "4-32-1169", "45/B", "12A"
                // allows "1st Floor" (5 alpha chars)
                if (p.matches("^[\\d][\\d\\-/,\\s]*.*") && p.replaceAll("[^a-zA-Z]","").length() < 4) continue;
 
                if (p.matches("(?i)^(near|phone|landmark):.*")) continue;
                if (p.matches(".*\\d{10}.*")) continue;   // phone numbers
                if (p.matches(".*\\d{6}.*")) continue;    // pincodes
                if (p.equalsIgnoreCase(city)) continue;
                if (p.matches("(?i)(telangana|karnataka|andhra pradesh|maharashtra|tamil nadu|india)")) continue;
                if (p.length() < 3) continue;
 
                // Avoid duplicate tokens (case-insensitive)
                boolean dup = false;
                for (String existing : areaTokens) {
                    if (existing.equalsIgnoreCase(p)) { dup = true; break; }
                }
                if (!dup) areaTokens.add(p);
            }
        }
     
        // ── Build candidate queries (most specific → least specific) ──────────
        java.util.List<String> queries = new java.util.ArrayList<>();
     
        // Candidate 1: last area token + city
        // (last tokens in address tend to be area/colony names, not building names)
        if (!areaTokens.isEmpty()) {
            // Try from the END of the list — colony/area names come after apartment names
            for (int i = areaTokens.size() - 1; i >= 0; i--) {
                String token = areaTokens.get(i).trim();
                if (token.length() >= 3 && !token.equalsIgnoreCase(city)) {
                    queries.add(token + ", " + city + ", India");
                    break;
                }
            }
        }
     
        // Candidate 2: first area token + city (building/apartment name area)
        if (!areaTokens.isEmpty()) {
            String first = areaTokens.get(0).trim();
            if (!first.equalsIgnoreCase(city) && first.length() >= 3) {
                String q = first + ", " + city + ", India";
                if (!queries.contains(q)) queries.add(q);
            }
        }
     
        // Candidate 3: all area tokens joined + city (full locality string)
        if (areaTokens.size() > 1) {
            StringBuilder sb = new StringBuilder();
            // Take middle tokens which are typically area names
            for (int i = 0; i < Math.min(areaTokens.size(), 3); i++) {
                if (sb.length() > 0) sb.append(", ");
                sb.append(areaTokens.get(i));
            }
            String q = sb + ", " + city + ", India";
            if (!queries.contains(q)) queries.add(q);
        }
     
        // Candidate 4: city only (always last resort)
        queries.add(city + ", India");
     
        System.out.println("GEO DEBUG: candidate queries=" + queries);
     
        // ── Try each query until Nominatim returns a usable result ────────────
        double lat = Double.NaN, lon = Double.NaN;
        String successQuery = "";
     
        for (int qi = 0; qi < queries.size(); qi++) {
            String query = queries.get(qi);
            try {
                System.out.println("GEO DEBUG: trying [" + (qi+1) + "/" + queries.size() + "] query=[" + query + "]");
     
                String encodedQuery = URLEncoder.encode(query, StandardCharsets.UTF_8);
                URL url = new URL(NOMINATIM_URL + encodedQuery);
                HttpURLConnection conn = (HttpURLConnection) url.openConnection();
                conn.setRequestMethod("GET");
                conn.setRequestProperty("User-Agent", USER_AGENT);
                conn.setConnectTimeout(5000);
                conn.setReadTimeout(5000);
     
                if (conn.getResponseCode() != 200) {
                    conn.disconnect();
                    // Rate limit pause before retry
                    if (qi < queries.size() - 1) Thread.sleep(1100);
                    continue;
                }
     
                byte[] bytes = conn.getInputStream().readAllBytes();
                String body = new String(bytes, StandardCharsets.UTF_8).trim();
                conn.disconnect();
     
                if (body.equals("[]") || body.isEmpty()) {
                    System.out.println("GEO DEBUG: empty result for query=[" + query + "]");
                    if (qi < queries.size() - 1) Thread.sleep(1100);
                    continue;
                }
     
                double tryLat = extractDouble(body, "\"lat\":");
                double tryLon = extractDouble(body, "\"lon\":");
     
                if (!Double.isNaN(tryLat) && !Double.isNaN(tryLon)) {
                    lat = tryLat;
                    lon = tryLon;
                    successQuery = query;
                    System.out.println("GEO DEBUG: hit! query=[" + query + "] lat=" + lat + " lon=" + lon);
                    break;
                }
     
                if (qi < queries.size() - 1) Thread.sleep(1100);
     
            } catch (InterruptedException ie) {
                Thread.currentThread().interrupt();
                break;
            } catch (Exception e) {
                System.out.println("GEO DEBUG: exception on query=[" + query + "] err=" + e.getMessage());
                if (qi < queries.size() - 1) {
                    try { Thread.sleep(1100); } catch (InterruptedException ie2) { Thread.currentThread().interrupt(); break; }
                }
            }
        }
     
        // ── All Nominatim queries failed → try locality fallback first ──────────
        if (Double.isNaN(lat) || Double.isNaN(lon)) {
            // Try each areaToken against the fallback distance map.
            // Handles hyper-local colonies Nominatim doesn't index
            // (e.g. "allwyncolony", "sainagar") that our map does know.
            String fallbackLocality = null;
            double fallbackDist     = -1;
            for (int i = areaTokens.size() - 1; i >= 0; i--) {
                double d = getFallbackDistance(areaTokens.get(i));
                if (d < 20.0) { // 20.0 = default/unknown; anything less = known locality
                    fallbackLocality = areaTokens.get(i);
                    fallbackDist     = d;
                    break;
                }
            }
            if (fallbackDist >= 0 && fallbackDist < 20.0) {
                System.out.println("GEO DEBUG: locality fallback hit! token=["
                    + fallbackLocality + "] dist=" + fallbackDist);
                fallbackResponse(fallbackLocality, resp);
            } else {
                System.out.println("GEO DEBUG: all queries failed, city fallback for city=" + city);
                fallbackResponse(city.trim(), resp);
            }
            return;
        }
     
        // ── Success: calculate charge ─────────────────────────────────────────
        DeliveryInfo info = DeliveryChargeUtil.calculate(lat, lon);
        System.out.println("GEO DEBUG: final dist=" + info.distanceKm
            + " charge=" + info.chargeRupees
            + " via=[" + successQuery + "]");
     
        JSONObject result = new JSONObject();
        result.put("success",    true);
        result.put("distanceKm", info.distanceKm);
        result.put("charge",     info.chargeRupees);
        result.put("label",      info.tierLabel);
        result.put("isFree",     info.chargeRupees == 0);
        result.put("lat",        lat);
        result.put("lon",        lon);
     
        resp.getWriter().write(result.toString());
    }
 
    private void fallbackResponse(String city, HttpServletResponse resp) throws IOException {
        // Known approximate distances from store (km) — extend this list for your area
        double distanceKm = getFallbackDistance(city);
        int charge = DeliveryChargeUtil.getChargeForDistance(distanceKm);
 
        JSONObject result = new JSONObject();
        result.put("success",     true);
        result.put("distanceKm",  distanceKm);
        result.put("charge",      charge);
        result.put("label",       "₹" + charge + " delivery (estimated for " + capitalize(city) + ")");
        result.put("isFree",      charge == 0);
        result.put("fallback",    true);
 
        resp.getWriter().write(result.toString());
    }
 
    private void retryWithCityOnly(String city, HttpServletResponse resp) throws IOException {
        try {
            System.out.println("GEO DEBUG: retrying with city only=[" + city + "]");
            String encodedQuery = URLEncoder.encode(city + ", India", StandardCharsets.UTF_8);
            URL url = new URL(NOMINATIM_URL + encodedQuery);
            HttpURLConnection conn = (HttpURLConnection) url.openConnection();
            conn.setRequestMethod("GET");
            conn.setRequestProperty("User-Agent", USER_AGENT);
            conn.setConnectTimeout(4000);
            conn.setReadTimeout(4000);
 
            if (conn.getResponseCode() == 200) {
                byte[] bytes = conn.getInputStream().readAllBytes();
                String body = new String(bytes, StandardCharsets.UTF_8).trim();
                conn.disconnect();
 
                if (!body.equals("[]") && !body.isEmpty()) {
                    double lat = extractDouble(body, "\"lat\":");
                    double lon = extractDouble(body, "\"lon\":");
                    if (!Double.isNaN(lat) && !Double.isNaN(lon)) {
                        DeliveryInfo info = DeliveryChargeUtil.calculate(lat, lon);
                        System.out.println("GEO DEBUG: retry success lat=" + lat + " lon=" + lon + " dist=" + info.distanceKm + " charge=" + info.chargeRupees);
                        JSONObject result = new JSONObject();
                        result.put("success",    true);
                        result.put("distanceKm", info.distanceKm);
                        result.put("charge",     info.chargeRupees);
                        result.put("label",      info.tierLabel);
                        result.put("isFree",     info.chargeRupees == 0);
                        result.put("lat",        lat);
                        result.put("lon",        lon);
                        resp.getWriter().write(result.toString());
                        return;
                    }
                }
            }
        } catch (Exception e) {
            System.out.println("GEO DEBUG: retry exception=" + e.getMessage());
        }
 
        // Both attempts failed — use distance map fallback
        System.out.println("GEO DEBUG: both Nominatim attempts failed, using fallback for city=" + city);
        fallbackResponse(city, resp);
    }
 
    private double getFallbackDistance(String city) {
        if (city == null) return 20;
        switch (city.toLowerCase().trim()) {
            // Hyderabad areas — tune to match your store location
        case "allwyncolony":
        case "allwyn colony":  return 0.5;
        case "sainagar":
        case "sai nagar":      return 1.0;
        case "kukatpally":     return 2.0;
        case "kphb":           return 1.5;
        case "miyapur":        return 6.0;
        case "bachupally":     return 10.0;
        case "madhapur":       return 12.0;
        case "gachibowli":     return 14.0;
        case "hyderabad":      return 18.0;
        case "begumpet":       return 16.0;
        case "secunderabad":   return 20.0;
            default:                  return 20.0;  // default unknown city
        }
    }
 
    /** Simple lat/lon extractor from Nominatim JSON without full array parsing */
    private double extractDouble(String json, String key) {
        try {
            int idx = json.indexOf(key);
            if (idx == -1) return Double.NaN;
            int start = idx + key.length();
            // skip whitespace and quotes
            while (start < json.length() && (json.charAt(start) == ' ' || json.charAt(start) == '"')) start++;
            int end = start;
            while (end < json.length() && (Character.isDigit(json.charAt(end)) || json.charAt(end) == '.' || json.charAt(end) == '-')) end++;
            return Double.parseDouble(json.substring(start, end));
        } catch (Exception e) {
            return Double.NaN;
        }
    }
 
    private String capitalize(String s) {
        if (s == null || s.isEmpty()) return s;
        return Character.toUpperCase(s.charAt(0)) + s.substring(1);
    }
}
 