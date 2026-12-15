<?php
    $conn = new PDO('mysql:host=localhost;dbname=MetalStorm;charset=utf8', 'site', 'Site#Public');
    $conn->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    $result = $conn->query("SELECT * FROM concerts");
    $concerts = $result->fetchAll(PDO::FETCH_ASSOC);
    foreach($concerts as $concert) {
        echo "<p>" . $concert['nom_groupe'] . " - " . $concert['date_concert'] . "</p>";
}
?>
