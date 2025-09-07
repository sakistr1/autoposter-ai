# production_engine/routers/posts.py
from pathlib import Path
from fastapi import APIRouter, HTTPException
from fastapi.responses import FileResponse

router = APIRouter(tags=["posts"], include_in_schema=False)

GEN_DIR = Path("static/generated")

def _file_or_404(path: Path, media_type: str) -> FileResponse:
    if not path.exists():
        raise HTTPException(status_code=404, detail="Not Found")
    # FileResponse αναλαμβάνει ETag/Last-Modified headers αυτόματα
    return FileResponse(path, media_type=media_type)

@router.get("/post_{post_id}.jpg")
async def get_post_jpg(post_id: str):
    return _file_or_404(GEN_DIR / f"post_{post_id}.jpg", "image/jpeg")

@router.head("/post_{post_id}.jpg")
async def head_post_jpg(post_id: str):
    return await get_post_jpg(post_id)
