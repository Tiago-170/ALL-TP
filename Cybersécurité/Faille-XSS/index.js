// recupere les modules
var http = require('http'); 
var url = require('url');

// cree un serveur http qui ecoute au port 4000
http.createServer(function (req, res) { 
    // recupere la requete dans l'url
    const query = url.parse(req.url,true).query; 
    res.writeHead(200, { 'Content-Type': 'text/html' }); 

    // affiche le contenue de la requete
    res.end(query.data +'');
    console.log(query);
}).listen(4000);