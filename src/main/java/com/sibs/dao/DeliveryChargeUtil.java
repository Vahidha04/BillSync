package com.sibs.dao;
 
import java.math.BigDecimal;
import java.math.RoundingMode;
 
/**
 
 * ─────────────────────────────────────────────────────────────────
 *  Distance          Charge
 *  ≤ 3 km           ₹0     (free local delivery)
 *  3 – 8 km         ₹30
 *  8 – 15 km        ₹50
 *  15 – 25 km       ₹80
 *  25 – 50 km       ₹120
 *  50 – 100 km      ₹199
 *  > 100 km         ₹299  (or configurable max)
 * ─────────────────────────────────────────────────────────────────
 *
 
 */
public class DeliveryChargeUtil {
 
    // ── Store location (update these to your actual store address) ──────────
	private static final double STORE_LAT = 17.4849;
	private static final double STORE_LNG = 78.3996;
    // ── Delivery tiers ───────────────────────────────────────────────────────
    private static final double[] TIER_KM      = {  3,   8,  15,  25,   50, 100 };
    private static final int[]    TIER_CHARGE   = {  0,  30,  50,  80,  120, 199, 299 };
    //   index:                                     ≤3  ≤8  ≤15 ≤25  ≤50 ≤100  >100
 
    private static final double EARTH_RADIUS_KM = 6371.0;
 
    // ────────────────────────────────────────────────────────────────────────
 
    /**
     * Calculate straight-line distance in km between store and given lat/lng.
     */
    public static double calculateDistanceKm(double customerLat, double customerLng) {
        double dLat = Math.toRadians(customerLat - STORE_LAT);
        double dLng = Math.toRadians(customerLng - STORE_LNG);
 
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2)
                 + Math.cos(Math.toRadians(STORE_LAT))
                   * Math.cos(Math.toRadians(customerLat))
                   * Math.sin(dLng / 2) * Math.sin(dLng / 2);
 
        double c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
        double distanceKm = EARTH_RADIUS_KM * c;
 
        // Round to 2 decimal places
        return BigDecimal.valueOf(distanceKm)
                         .setScale(2, RoundingMode.HALF_UP)
                         .doubleValue();
    }
 
    /**
     * Return the delivery charge (₹) for a given distance in km.
     */
    public static int getChargeForDistance(double distanceKm) {
        for (int i = 0; i < TIER_KM.length; i++) {
            if (distanceKm <= TIER_KM[i]) {
                return TIER_CHARGE[i];
            }
        }
        return TIER_CHARGE[TIER_CHARGE.length - 1]; // max tier
    }
 
    /**
     * Convenience: compute both distance and charge together.
     * Returns int[]{chargeRupees, distanceKmX100}  (distance × 100 to avoid float in return)
     */
    public static DeliveryInfo calculate(double customerLat, double customerLng) {
        double km     = calculateDistanceKm(customerLat, customerLng);
        int    charge = getChargeForDistance(km);
        return new DeliveryInfo(km, charge);
    }
 
    /** Simple result container */
    public static class DeliveryInfo {
        public final double distanceKm;
        public final int    chargeRupees;
        public final String tierLabel;
 
        public DeliveryInfo(double distanceKm, int chargeRupees) {
            this.distanceKm   = distanceKm;
            this.chargeRupees = chargeRupees;
            this.tierLabel    = buildLabel(distanceKm, chargeRupees);
        }
 
        private static String buildLabel(double km, int charge) {
            if (charge == 0)   return "Free delivery (within " + km + " km)";
            return "₹" + charge + " delivery (" + km + " km from store)";
        }
 
        public BigDecimal chargeAsBigDecimal() {
            return BigDecimal.valueOf(chargeRupees);
        }
    }
 
    // ── Store info accessors (used by checkout JSP to show store location) ──
    public static double getStoreLat()     { return STORE_LAT; }
    public static double getStoreLng()     { return STORE_LNG; }
 
    /**
     * Returns the full tier table as a JSON string for use in JS.
     * Format: [{maxKm:3,charge:0},{maxKm:8,charge:30},...]
     */
    public static String getTierTableJson() {
        StringBuilder sb = new StringBuilder("[");
        for (int i = 0; i < TIER_KM.length; i++) {
            if (i > 0) sb.append(",");
            sb.append("{\"maxKm\":").append(TIER_KM[i])
              .append(",\"charge\":").append(TIER_CHARGE[i]).append("}");
        }
        sb.append(",{\"maxKm\":99999,\"charge\":").append(TIER_CHARGE[TIER_CHARGE.length - 1]).append("}]");
        return sb.toString();
    }
}
 