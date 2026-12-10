# Categories page admin setup

The Categories page shows only categories returned by `get_categories_hierarchical`. Until the parent groups below exist, it places existing root service categories under the matching presentation headings. Once a parent exists, the page reads its name and children from the backend. Card names, images, IDs, and availability come from backend records in both cases. Upload a normal photo as each parent category image for the homepage. The small header icon is chosen in the customer app by the parent's slug; it does not replace that image.

| Parent category | Required slug | Header icon |
| --- | --- | --- |
| Car Care Services | `car-care-services` | Car |
| Home Cleaning Services | `home-cleaning-services` | Home |
| Pest Control Services | `pest-control-services` | Pest |
| Furniture & Other Services | `furniture-other-services` | Furniture |

Add these child categories under the corresponding parent, using the photos in `assets/images/category_*.jpg` where an image is needed. Keep existing category IDs and images when moving an existing category; provider and service links belong to those IDs.

| Parent | Child slugs, in display order |
| --- | --- |
| Car Care Services | `car-wash`, `car-polishing`, `interior-cleaning`, `headlight-restoration` |
| Home Cleaning Services | `sofa-cleaning`, `carpet-cleaning`, `hourly-maids`, `window-cleaning` |
| Pest Control Services | `pest-control`, `water-tank-cleaning`, `ac-cleaning`, `pool-cleaning` |
| Furniture & Other Services | `furniture-cleaning`, `mattress-cleaning`, `curtain-cleaning` |

The admin panel currently refuses to make the existing Car Wash category a child because it already has 4x4, salon, motorbike, caravan, and boat children. Leave Car Wash as a root category. The customer app includes that existing backend record in the Car Care group automatically, without duplicating it. Move the other existing service categories only if their current provider and service flows remain correct.

The customer app homepage continues to show individual service categories with services, using their backend images. The hierarchical endpoint omits provider counts, so the Categories page reads and caches `total_providers` from the homepage API for the customer's selected location. A positive count shows the number of providers and zero shows **Coming soon**. If that count is unavailable, the page shows **— Providers** for a category with services instead of inventing a provider number.
