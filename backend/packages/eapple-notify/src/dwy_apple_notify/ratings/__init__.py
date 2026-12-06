"""独立的 Apple 全版本评分采集、日周月对比与持久日报。"""

from .client import EAppleRatingClient
from .formatting import rating_report_summary
from .models import AppleRating, AppleRatingsConfig, RatingApp, RatingCollectionError
from .runtime import RatingRuntime, install_rating_monitor
from .service import ERatingMonitor
from .storage import ERatingStore, RatingTables, build_rating_tables

__all__ = [
    "AppleRating",
    "EAppleRatingClient",
    "AppleRatingsConfig",
    "RatingApp",
    "RatingCollectionError",
    "ERatingMonitor",
    "RatingRuntime",
    "ERatingStore",
    "RatingTables",
    "build_rating_tables",
    "install_rating_monitor",
    "rating_report_summary",
]
