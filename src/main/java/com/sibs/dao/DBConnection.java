package com.sibs.dao;
 
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
 
public class DBConnection {
 
    private static final String URL =
            "jdbc:mysql://localhost:3306/sibs_db"
            + "?useSSL=false"
            + "&allowPublicKeyRetrieval=true"
            + "&serverTimezone=Asia/Kolkata"
            + "&autoReconnect=true"
            + "&connectTimeout=10000"
            + "&socketTimeout=30000";
 
    private static final String USERNAME = "root";
    private static final String PASSWORD = "dvahida@123";
 
    static {
        try {
            Class.forName("com.mysql.cj.jdbc.Driver");
            System.out.println("MySQL driver loaded.");
        } catch (ClassNotFoundException e) {
            throw new RuntimeException("MySQL driver not found", e);
        }
    }
 
    /**
     * Returns a NEW connection on every call.
     *
     * Always use inside try-with-resources so it gets closed properly:
     *   try (Connection conn = DBConnection.getConnection()) { ... }
     *
     * Why not singleton? Because servlets close() the connection at the
     * end of try-with-resources, leaving the singleton dead for the next
     * request — causing "NativeSession is null" crashes.
     */
    public static Connection getConnection() throws SQLException {
        return DriverManager.getConnection(URL, USERNAME, PASSWORD);
    }
}