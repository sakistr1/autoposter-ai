from fastapi import APIRouter, HTTPException, Response
from fastapi.responses import FileResponse
from pathlib import Path

router = APIRouter()

# static/generated/post_<id>.jpg
GENERATED_DIR = Path(__file__).resolve().parents[1] / "static" / "generated"

@router.head("/post_{pid}.jpg")
async def head_post_image(pid: str):
    """
    Επιστρέφει 200 αν υπάρχει το αρχείο post_<id>.jpg, αλλιώς 404.
    Χρήσιμο για γρήγορο έλεγχο ύπαρξης.
    """
    path = GENERATED_DIR / f"post_{pid}.jpg"
    if not path.exists():
        raise HTTPException(status_code=404, detail="Not Found")
    return Response(status_code=200)

@router.get("/post_{pid}.jpg")
async def get_post_image(pid: str):
    """
    Σερβίρει το αρχείο post_<id>.jpg από το static/generated.
    Απενεργοποιούμε το caching για να αποφεύγονται «κολλημένα» 404.
    """
    path = GENERATED_DIR / f"post_{pid}.jpg"
    if not path.exists():
        raise HTTPException(status_code=404, detail="Not Found")
    headers = {"Cache-Control": "no-cache, no-store, must-revalidate"}
    return FileResponse(path, media_type="image/jpeg", headers=headers)
