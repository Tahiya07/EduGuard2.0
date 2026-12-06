import sys

if "--verify-fl-runtime" in sys.argv:
    import pandas  # noqa: F401
    import sklearn.metrics  # noqa: F401
    import scipy  # noqa: F401
    from training.federated import client, server, transport  # noqa: F401

    print("Packaged pandas, scikit-learn metrics, SciPy, and Federated Bloom imports are available.")
    raise SystemExit(0)

import uvicorn
from backend.main import app

#testing2

if __name__ == "__main__":
    uvicorn.run(
        app,
        host="127.0.0.1",
        port=8000,
        log_level="info",
    )
