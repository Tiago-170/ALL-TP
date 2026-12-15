<?php
    $conn = new PDO('mysql:host=localhost;dbname=MetalStorm;charset=utf8', 'site', 'Site#Public');
    $conn->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    $result = $conn->query("SELECT * FROM concerts");
    $concerts = $result->fetchAll(PDO::FETCH_ASSOC);

    $dsn = "mysql:host=localhost;dbname=MetalStorm;charset=utf8";
    $user = "gestion";
    $pass = "aaaa";

    $conngestion = new PDO('mysql:host=localhost;dbname=MetalStorm;charset=utf8', 'gestion', 'aaaa');
    $conngestion->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['concert_id'])) {
        $concert_id = $_POST['concert_id'];
        $stmt = $conngestion->prepare("INSERT INTO reservations (id_utilisateur, id_concert, date_reservation) VALUES (1, :concert_id, NOW())");
        $stmt->bindParam(':concert_id', $concert_id);
        $stmt->execute();
    }
?>

<!DOCTYPE html>
<html lang="fr">
  <head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Gestionnaire de concerts</title>
  </head>
  <body>
    <?php
    echo "
            <table>
                <tr>
                    <th>Date concert</th>
                    <th>Nom groupe</th>
                    <th>Reservation</th>
                </tr>
        ";
    foreach ($concerts as $concert) {
        echo "
                <tr>
                    <td> {$concert['date_concert']} </td>
                    <td> {$concert['nom_groupe']} </td>
                    <td>
                      <form action='./gestionnaire.php' method='post'>
                        <input type='hidden' name='concert_id' value='{$concert['id']}'>
                        <input type='submit' name='reservation' value='Réserver'>
                      </form>
                    </td>
                </tr>
            ";
    }
    echo "</table>";
    ?>
  </body>
</html>
