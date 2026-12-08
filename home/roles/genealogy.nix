# home/roles/genealogy.nix
# Hobby family-history research: building and charting the family tree.
# Workstation-only (ADR-0026). The Gramps database lives in the user's
# ~/.local/share/gramps and is not managed here; addons are installed from
# Gramps' own Addon Manager.
{
  pkgs,
  lib,
  osConfig,
  ...
}: {
  config = lib.mkIf osConfig.host.workstation {
    home.packages = with pkgs; [
      gramps # nixpkgs build bundles graphviz (charts), osm-gps-map, gexiv2
      lifelines # scriptable GEDCOM database/report tool for the terminal

      # Digitising records: scan → OCR → tag
      naps2 # batch scanning to multi-page PDF
      ocrmypdf # searchable text layer for scanned records (wraps tesseract)
      exiftool # embed names/dates/places in scanned photos; Gramps reads it
    ];
  };
}
