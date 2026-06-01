<%@ page language="java" contentType="text/html; charset=UTF-8"
    pageEncoding="UTF-8"%>
<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<title>error page</title>
</head>
<body>
<h2>Oops! Something went wrong.</h2>
    <p style="color:red;">${errorMsg}</p>
    <a href="login.jsp">Go back home</a>
</body>
</html>