from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from fastapi.responses import FileResponse, Response
import json
from pathlib import Path

import models
import database
from token_module import get_current_user

# Προαιρετικό: χρησιμοποιούμε το δικό σου PostCreate, αλλιώς φτιάχνουμε fallback
try:
    from schemas import PostCreate  # περιμένουμε fields: product_id, mode
except Exception:
    from pydantic import BaseModel
    class PostCreate(BaseModel):
        product_id: int | None = None
        mode: str = "normal"

# Αν έχεις services.post_generator, το χρησιμοποιούμε για να φτιάξουμε caption/media
try:
    from services import post_generator
except Exception:
    post_generator = None

router = APIRouter()


def _media_list(v):
    if v is None:
        return []
    if isinstance(v, list):
        return v
    try:
        return json.loads(v)
    except Exception:
        return [str(v)]


# ---------- LIST ----------
@router.get("/me/posts")
def list_posts(db: Session = Depends(database.get_db),
               current_user: models.User = Depends(get_current_user)):
    q = (
        db.query(models.Post)
        .filter(models.Post.owner_id == current_user.id)
        .order_by(models.Post.created_at.desc())
    )
    out = []
    for p in q.all():
        out.append({
            "id": p.id,
            "title": getattr(p, "title", None),
            "type": getattr(p, "type", None),
            "status": getattr(p, "status", None),
            "created_at": getattr(p, "created_at", None),
            "media_urls": _media_list(getattr(p, "media_urls", None)),
        })
    return out


# ---------- DETAIL ----------
@router.get("/me/posts/{post_id}")
def get_post(post_id: int,
             db: Session = Depends(database.get_db),
             current_user: models.User = Depends(get_current_user)):
    p = (
        db.query(models.Post)
        .filter(models.Post.id == post_id, models.Post.owner_id == current_user.id)
        .first()
    )
    if not p:
        raise HTTPException(status_code=404, detail="not found")
    return {
        "id": p.id,
        "title": getattr(p, "title", None),
        "content": getattr(p, "content", None),
        "type": getattr(p, "type", None),
        "status": getattr(p, "status", None),
        "created_at": getattr(p, "created_at", None),
        "media_urls": _media_list(getattr(p, "media_urls", None)),
    }


# ---------- CREATE (image) ----------
@router.post("/me/posts/image")
def create_image_post(
    post_data: PostCreate,
    db: Session = Depends(database.get_db),
    current_user: models.User = Depends(get_current_user),
):
    # Βρες προϊόν του χρήστη (αν δίνεται product_id)
    product = None
    if post_data.product_id is not None:
        product = (
            db.query(models.Product)
            .filter_by(id=post_data.product_id, user_id=current_user.id)
            .first()
        )
        if not product:
            raise HTTPException(status_code=404, detail="Product not found")

    # Γεννήτρια περιεχομένου (αν υπάρχει)
    gen_caption = None
    gen_media = []
    mode = getattr(post_data, "mode", "normal")
    if post_generator is not None and product is not None:
        try:
            post = post_generator.generate_image_post(product, mode)
            gen_caption = (post.get("caption") or "").strip() or None
            gen_media = post.get("media_urls") or []
        except Exception:
            # δεν σταματάμε, απλά συνεχίζουμε χωρίς generated caption/media
            pass

    # Fallbacks ώστε να μην πέσει το INSERT σε NOT NULL content
    title = getattr(product, "name", None) if product is not None else None
    content = gen_caption or "Post"

    new_post = models.Post(
        product_id=getattr(product, "id", None),
        type="image",
        title=title,
        content=content,                # <-- γεμίζουμε content (όχι caption) για να αποφύγουμε NOT NULL error
        owner_id=current_user.id,
        status="completed",
        media_urls=json.dumps(gen_media),
    )
    db.add(new_post)
    db.commit()
    db.refresh(new_post)

    return {
        "id": new_post.id,
        "title": new_post.title,
        "type": new_post.type,
        "status": new_post.status,
        "created_at": new_post.created_at,
        "media_urls": _media_list(new_post.media_urls),
    }


# static generated dir
GEN_DIR = Path('static/generated')
GEN_DIR.mkdir(parents=True, exist_ok=True)


@router.head("/post_{post_id}.jpg")
def head_post_jpg(post_id: str):
    path = GEN_DIR / f"post_{post_id}.jpg"
    if not path.exists():
        raise HTTPException(status_code=404, detail="Not Found")
    return Response(status_code=200)

@router.get("/post_{post_id}.jpg")
def get_post_jpg(post_id: str):
    path = GEN_DIR / f"post_{post_id}.jpg"
    if not path.exists():
        raise HTTPException(status_code=404, detail="Not Found")
    return FileResponse(path, media_type="image/jpeg")

@router.get("/post_{post_id}.meta.json")
def get_post_meta(post_id: str):
    path = GEN_DIR / f"post_{post_id}.meta.json"
    if not path.exists():
        raise HTTPException(status_code=404, detail="Not Found")
    return FileResponse(path, media_type="application/json")
