import json
import os
from langchain_core.vectorstores import InMemoryVectorStore

from langchain_core.documents import Document
from api.utils.utils import get_resource
from langchain_community.embeddings.fastembed import FastEmbedEmbeddings

# Pyinstaller
import fastembed


def _get_vectorstore_path() -> str:
    """Get writable path for icons vectorstore.

    In non-root / containerized environments the assets/ directory may be
    read-only, so we write the generated vectorstore to a writable cache
    directory instead (controlled via VECTORSTORE_CACHE_DIR or
    APP_DATA_DIRECTORY).
    """
    cache_dir = os.getenv(
        "VECTORSTORE_CACHE_DIR",
        os.path.join(os.getenv("APP_DATA_DIRECTORY", "/app/user_data"), ".cache"),
    )
    os.makedirs(cache_dir, exist_ok=True)
    return os.path.join(cache_dir, "icons_vectorstore.json")


def get_icons_vectorstore():
    vector_store_path = _get_vectorstore_path()

    embeddings = FastEmbedEmbeddings()

    if os.path.exists(vector_store_path):
        vector_store = InMemoryVectorStore.load(vector_store_path, embeddings)
        return vector_store

    vector_store = InMemoryVectorStore(embeddings)

    vector_store.dump(vector_store_path)

    with open(get_resource("assets/icons.json"), "r") as f:
        icons = json.load(f)

    icon_names = [icon["name"] for icon in icons["icons"]]
    documents = []
    for each in icon_names:
        if each.split("-")[-1] == "bold":
            documents.append(Document(id=each, page_content=each))

    vector_store.add_documents(documents)
    vector_store.dump(vector_store_path)
    return vector_store
