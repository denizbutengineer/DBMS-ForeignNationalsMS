
const express = require("express");

const app = express();

app.use(express.json());

app.get("/health", (req, res) => {
    res.json({
        status: "OK",
        service: "DBMS Backend"
    });
});

app.listen(3000, "127.0.0.1", () => {
    console.log("Backend running on port 3000");
});
