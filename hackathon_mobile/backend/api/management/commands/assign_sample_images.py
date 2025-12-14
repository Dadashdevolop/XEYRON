from django.core.management.base import BaseCommand
from api.models import Property

# Deterministic sample images for demo/seed purposes.
SAMPLE_IMAGES = [
    "https://images.unsplash.com/photo-1600585154340-be6161a56a0c?q=80&w=1600",
    "https://images.unsplash.com/photo-1600047509807-ba8f99d2cdde?q=80&w=1600",
    "https://images.unsplash.com/photo-1580587771525-78b9dba3b91d?q=80&w=1600",
    "https://images.unsplash.com/photo-1512917774080-9991f1c4c750?q=80&w=1600",
    "https://images.unsplash.com/photo-1484154218962-a197022b5858?q=80&w=1600",
    "https://images.unsplash.com/photo-1489376646075-cd00ac377029?q=80&w=1600",
    "https://images.unsplash.com/photo-1505691938895-1758d7feb511?q=80&w=1600",
    "https://images.unsplash.com/photo-1505691938895-83b0c4571a10?q=80&w=1600",
]


class Command(BaseCommand):
    help = "Assign sample images to Property records. Use --overwrite to replace existing image_url values."

    def add_arguments(self, parser):
        parser.add_argument(
            "--overwrite",
            action="store_true",
            help="Replace existing image_url values instead of only filling blanks.",
        )

    def handle(self, *args, **options):
        overwrite = options.get("overwrite", False)
        qs = Property.objects.all().order_by("id")
        total = qs.count()
        if not SAMPLE_IMAGES:
            self.stdout.write(self.style.ERROR("No sample images configured."))
            return

        updated = 0
        for idx, prop in enumerate(qs):
            if not overwrite and prop.image_url:
                continue
            image_url = SAMPLE_IMAGES[idx % len(SAMPLE_IMAGES)]
            if prop.image_url == image_url:
                continue
            prop.image_url = image_url[:300]
            prop.save(update_fields=["image_url"])
            updated += 1

        self.stdout.write(self.style.SUCCESS(f"Updated {updated} / {total} properties"))
