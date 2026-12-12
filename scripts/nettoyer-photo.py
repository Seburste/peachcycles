#!/usr/bin/env python3
"""Retire d'une photo JPEG ses métadonnées EXIF et XMP (position GPS, appareil, date), sans
toucher aux pixels : seuls les blocs APP1 sont supprimés, l'image n'est pas recompressée.

Usage : python3 scripts/nettoyer-photo.py photo.jpg [autre.jpg ...]   (fichiers modifiés sur place)

Refuse une photo dont l'EXIF demande une rotation (orientation différente de 1) : sans l'EXIF elle
s'afficherait couchée. Dans ce cas, la faire pivoter puis réenregistrer sur le Mac (Aperçu), et
recommencer.
"""
import struct
import sys


def segments(data):
    """Rend (marqueur, début, fin) de chaque segment avant les données d'image (SOS)."""
    if data[:2] != b"\xff\xd8":
        raise ValueError("ce n'est pas un JPEG")
    i = 2
    while i < len(data):
        if data[i] != 0xFF:
            raise ValueError("structure JPEG inattendue")
        marqueur = data[i + 1]
        if marqueur == 0xFF:  # octet de remplissage
            i += 1
            continue
        if marqueur == 0xDA:  # début des données d'image : le reste est copié tel quel
            yield marqueur, i, len(data)
            return
        longueur = struct.unpack(">H", data[i + 2:i + 4])[0]
        yield marqueur, i, i + 2 + longueur
        i += 2 + longueur


def orientation(app1):
    """Orientation EXIF (balise 0x0112) d'un bloc APP1, ou 1 si absente."""
    if not app1.startswith(b"Exif\x00\x00"):
        return 1
    tiff = app1[6:]
    ordre = "<" if tiff[:2] == b"II" else ">"
    ifd = struct.unpack(ordre + "I", tiff[4:8])[0]
    n = struct.unpack(ordre + "H", tiff[ifd:ifd + 2])[0]
    for k in range(n):
        e = ifd + 2 + 12 * k
        if struct.unpack(ordre + "H", tiff[e:e + 2])[0] == 0x0112:
            return struct.unpack(ordre + "H", tiff[e + 8:e + 10])[0]
    return 1


def nettoyer(chemin):
    data = open(chemin, "rb").read()
    garde, retires = bytearray(data[:2]), 0
    for marqueur, debut, fin in segments(data):
        if marqueur == 0xE1:
            if orientation(data[debut + 4:fin]) not in (0, 1):
                raise ValueError("la photo dépend de l'EXIF pour être affichée droite "
                                 "(la faire pivoter et la réenregistrer sur le Mac)")
            retires += 1
        else:
            garde += data[debut:fin]
    if retires:
        open(chemin, "wb").write(bytes(garde))
    return retires


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    erreur = False
    for chemin in sys.argv[1:]:
        try:
            n = nettoyer(chemin)
            print(f"{chemin} : {n} bloc(s) de métadonnées retiré(s)" if n else f"{chemin} : déjà propre")
        except (OSError, ValueError, struct.error) as e:
            print(f"{chemin} : NON TRAITÉ, {e}")
            erreur = True
    sys.exit(1 if erreur else 0)
