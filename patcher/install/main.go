// VHRAccess_install.exe - applies the VHRAccess patch to data.win (with backup).
// Start in the game folder. Parameter /u (or a file name containing "uninstall") restores the original.
package main

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"vhraccess/patcher/vpatch"
)

func say(s string) { fmt.Println(s) }

func waitEnter() {
	fmt.Println()
	fmt.Println("Press Enter to exit.")
	bufio.NewReader(os.Stdin).ReadString('\n')
}

func fileExists(p string) bool { _, err := os.Stat(p); return err == nil }

func main() {
	exe, _ := os.Executable()
	dir := filepath.Dir(exe)
	if wd, err := os.Getwd(); err == nil && fileExists(filepath.Join(wd, "data.win")) && !fileExists(filepath.Join(dir, "data.win")) {
		dir = wd
	}
	uninstall := strings.Contains(strings.ToLower(filepath.Base(exe)), "uninstall")
	for _, a := range os.Args[1:] {
		if a == "/u" || a == "-u" || a == "--uninstall" {
			uninstall = true
		}
	}
	code := run(dir, uninstall)
	waitEnter()
	os.Exit(code)
}

// isModded tells a data.win with the mod (any version) from an original one
func isModded(b []byte) bool { return bytes.Contains(b, []byte("obj_vhra")) }

// files of older test versions that now have English names
var oldFiles = []string{"VHRAccess_installieren.exe", "VHRAccess_deinstallieren.bat", "VHRAccess_Daten_sammeln.bat", "VHRAccess_LIESMICH.txt"}

func removeOldFiles(dir string) {
	for _, f := range oldFiles {
		os.Remove(filepath.Join(dir, f))
	}
}

func run(dir string, uninstall bool) int {
	win := filepath.Join(dir, "data.win")
	backup := filepath.Join(dir, "data.win.vhra_original")
	patchFile := filepath.Join(dir, "VHRAccess", "VHRAccess_data.vpatch")
	say("VHRAccess setup - Victory Heat Rally")
	if !fileExists(win) {
		say("Error: data.win not found. Please extract the mod files directly into the Victory Heat Rally game folder and start it there.")
		return 1
	}
	if uninstall {
		if !fileExists(backup) {
			say("No backup found. The game is probably unchanged. If needed, let Steam verify the game files.")
			return 1
		}
		if cur, err := os.ReadFile(win); err == nil && !isModded(cur) {
			// Steam has already replaced data.win (game update or file check): never put the old backup over it
			os.Remove(backup)
			say("The game's data.win is already an original file, so the mod is not active. The old backup was removed. You can delete the VHRAccess folder.")
			return 0
		}
		b, err := os.ReadFile(backup)
		if err == nil {
			err = os.WriteFile(win, b, 0644)
		}
		if err != nil {
			say("Error while restoring: " + err.Error())
			return 1
		}
		os.Remove(backup)
		say("Original data.win restored. The mod is no longer active. You can delete the VHRAccess folder.")
		return 0
	}
	patch, err := os.ReadFile(patchFile)
	if err != nil {
		say("Error: VHRAccess\\VHRAccess_data.vpatch is missing. Please extract the whole ZIP into the game folder.")
		return 1
	}
	h, err := vpatch.ReadHeader(patch)
	if err != nil {
		say("Error: " + err.Error())
		return 1
	}
	cur, err := os.ReadFile(win)
	if err != nil {
		say("Error reading data.win: " + err.Error())
		return 1
	}
	sum := sha256.Sum256(cur)
	if sum == h.New {
		removeOldFiles(dir)
		say("The mod is already installed. You can start the game.")
		return 0
	}
	var orig []byte
	if sum == h.Old {
		orig = cur
	} else if fileExists(backup) && isModded(cur) {
		// maybe an older mod version is installed: use the backup
		b, err := os.ReadFile(backup)
		if err == nil && sha256.Sum256(b) == h.Old {
			orig = b
			say("An older mod version is being replaced.")
		}
	}
	if orig == nil {
		say("The mod does not know this game version (data.win differs). The game was probably updated. Please get in touch for a matching mod version. Nothing was changed.")
		return 1
	}
	out, err := vpatch.Apply(orig, patch)
	if err != nil {
		say("Error while patching: " + err.Error())
		return 1
	}
	if b, err := os.ReadFile(backup); err != nil || sha256.Sum256(b) != h.Old {
		if err := os.WriteFile(backup, orig, 0644); err != nil {
			say("Error: backup could not be written: " + err.Error())
			return 1
		}
	}
	tmp := win + ".vhra_tmp"
	if err := os.WriteFile(tmp, out, 0644); err != nil {
		say("Error while writing: " + err.Error())
		return 1
	}
	os.Remove(win)
	if err := os.Rename(tmp, win); err != nil {
		say("Error replacing data.win: " + err.Error())
		return 1
	}
	removeOldFiles(dir)
	say("Done. VHRAccess is installed, the original data.win is backed up as data.win.vhra_original. Start the game now. After a game update or a Steam file check, run this program again.")
	return 0
}
