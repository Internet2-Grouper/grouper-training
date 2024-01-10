<!DOCTYPE html>
<html>
<head>
    <title>User Attributes</title>
</head>
<body>

<p><a href="/Shibboleth.sso/Logout">SP Logout</a></p>


<?php

$headers = [];
foreach ($_SERVER as $key => $value) {
    if (preg_match('/^([a-z])|(Shib)|REMOTE_USER/', $key)) {
        $headers[$key] = $value;
    }
}

ksort($headers);

foreach ($headers as $header => $value) {
    echo "$header: $value<br/>";
}
?>

<p>* This list is a filtered list of environment variables containing the <a href="/Shibboleth.sso/Session">Shibboleth SP attributes</a>.</p>

<p>Test access to the <a href="/app/admin/">student wiki</a> (requires eduPersonEntitlement value http://sp.example.org/wiki)
</body>
</html>
