import AssetModuleFactory from "asset-loader";
import LiteXLFactory from "lite-xl";
import { $ } from "./utils";

/**
 * Handles uncaught error.
 * @param {Error} e
 */
function handleError(e) {
  const text = e?.message || e?.reason || e?.toString() || "Unknown error";
  window.LiteXL?.showOverlay(
    "Oops, Lite XL has crashed!",
    `
      <p>${text}</p>
      <p>Please check the console (F12/Ctrl+Shift+I) for detailed information.</p>
      <p>You can refresh the page to load Lite XL again.<br />If you continue to face issues, you can try to <a href="./advanced.html">clear the cache.</a></p>
    `
  );
  console.error(text);
}

let started = false;

const scriptDir = new URL(".", document.currentScript.src).href;
const Module = AssetModuleFactory({
  locateFile: (path, prefix) => (path.endsWith(".json") ? scriptDir : prefix) + path,
});

Module.preRun = Module.preRun ?? [];

// add preRun functions to mount fs
Module.preRun.push((module) => {
  const { addRunDependency, removeRunDependency, FS, IDBFS, ENV } = module;
  ENV["LITE_SCALE"] = window.devicePixelRatio.toString();

  // mount and sync IDBFS
  addRunDependency("mountHome");
  ["/home", "/home/web_user"].forEach((p) => {
    try {
      FS.mkdir(p);
    } catch (err) { }
  });
  module.setStatus("Mounting home directory...");
  FS.mount(IDBFS, { autoPersist: true }, "/home/web_user");
  FS.syncfs(true, function (err) {
    if (err) {
      console.error("cannot sync IDBFS():", err);
    } else {
      FS.chdir("/home/web_user");
    }
    removeRunDependency("mountHome");
  });
});

Module.onRuntimeInitialized = () => {
  started = true;
  window.LiteXL?.hideOverlay();
  $("#canvas").oncontextmenu = (e) => e.preventDefault();
};

// attach something to handle Lite XL quitting
Module.onExit = (status) => {
  if (status === 0) {
    window.LiteXL?.showOverlay("Oops, Lite XL is closed!", "<p>You can refresh the page to load Lite XL again.</p>");
  } else {
    window.LiteXL?.showOverlay(
      "Oops, Lite XL has crashed!",
      `
        <p>Program exited with status ${status}</p>
        <p>Please check the console (F12/Ctrl+Shift+I) for detailed information.</p>
        <p>You can refresh the page to load Lite XL again.<br />If you continue to face issues, you can try to <a href="./advanced.html">clear the cache.</a></p>
      `
    );
  }
};

/**
 * Writes a string as a series of keyboard events.
 * @param {InputEvent|CompositionEvent} e
 */
function addInput(e) {
  if (e.data) {
    // emulate keypress events
    for (const char of [...e.data]) {
      window.dispatchEvent(
        new KeyboardEvent("keypress", {
          key: char,
          isComposing: e.isComposing,
          charCode: char.charCodeAt(char.length - 1),
        }),
      );
    }
  }
}

// attach canvas to module
window.addEventListener("load", () => {
  Module["canvas"] = $("#canvas");

  // hook up our text input
  const textInput = $("#textinput");
  Module["setStatus"] = (s) => window.LiteXL?.setStatus(s ?? "Initializing...");

  // ignore composition text, only get end result
  textInput.addEventListener("compositionend", addInput);
  textInput.addEventListener("input", (e) => {
    if (e.inputType == "deleteContentBackward") {
      const ev = {
        isComposing: e.isComposing,
        code: "Backspace",
      };
      // keypress does not send backspace events
      window.dispatchEvent(new KeyboardEvent("keydown", ev));
      window.dispatchEvent(new KeyboardEvent("keyup", ev));
    } else if (!e.isComposing) addInput(e);
  });

  window.addEventListener("error", handleError);
  window.addEventListener("unhandledrejection", handleError);

  LiteXLFactory(Module)
    .then(() => console.log("Lite XL initialized. Good luck!"))
    .catch((err) => console.error("Error initializing Lite XL", err));
});
