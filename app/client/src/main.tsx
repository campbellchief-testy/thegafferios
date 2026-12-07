import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import App from "./App";
import "./game/index.css";
import "./game/PlayerGame.css";
import "./foundation.css";

createRoot(document.getElementById("root")!).render(<StrictMode><App /></StrictMode>);
