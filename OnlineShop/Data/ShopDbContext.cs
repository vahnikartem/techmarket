using Microsoft.EntityFrameworkCore;
using OnlineShop.Models;

namespace OnlineShop.Data;

// Схема БД створюється скриптом db/init.sql (database-first),
// тому контекст лише описує відображення сутностей на наявні таблиці.
public class ShopDbContext(DbContextOptions<ShopDbContext> options) : DbContext(options)
{
    public DbSet<User> Users => Set<User>();
    public DbSet<Address> Addresses => Set<Address>();
    public DbSet<Category> Categories => Set<Category>();
    public DbSet<Brand> Brands => Set<Brand>();
    public DbSet<Product> Products => Set<Product>();
    public DbSet<InventoryItem> Inventory => Set<InventoryItem>();
    public DbSet<ProductImage> ProductImages => Set<ProductImage>();
    public DbSet<CartItem> CartItems => Set<CartItem>();
    public DbSet<Order> Orders => Set<Order>();
    public DbSet<OrderItem> OrderItems => Set<OrderItem>();
    public DbSet<Payment> Payments => Set<Payment>();
    public DbSet<Shipment> Shipments => Set<Shipment>();
    public DbSet<Review> Reviews => Set<Review>();
    public DbSet<PriceHistory> PriceHistory => Set<PriceHistory>();
    public DbSet<CatalogItem> Catalog => Set<CatalogItem>();

    // У БД дати зберігаються як TIMESTAMP (без часового поясу)
    protected override void ConfigureConventions(ModelConfigurationBuilder cb)
    {
        cb.Properties<DateTime>().HaveColumnType("timestamp without time zone");
        cb.Properties<DateTime?>().HaveColumnType("timestamp without time zone");
    }

    protected override void OnModelCreating(ModelBuilder mb)
    {
        mb.Entity<User>(e =>
        {
            e.ToTable("users");
            e.HasKey(x => x.UserId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql("CURRENT_TIMESTAMP");
        });

        mb.Entity<Address>(e =>
        {
            e.ToTable("addresses");
            e.HasKey(x => x.AddressId);
            e.HasOne(x => x.User).WithMany(u => u.Addresses).HasForeignKey(x => x.UserId);
        });

        mb.Entity<Category>(e =>
        {
            e.ToTable("categories");
            e.HasKey(x => x.CategoryId);
            e.HasOne(x => x.Parent).WithMany(x => x.Children).HasForeignKey(x => x.ParentId);
        });

        mb.Entity<Brand>(e =>
        {
            e.ToTable("brands");
            e.HasKey(x => x.BrandId);
        });

        mb.Entity<Product>(e =>
        {
            e.ToTable("products");
            e.HasKey(x => x.ProductId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql("CURRENT_TIMESTAMP");
            e.HasOne(x => x.Category).WithMany(c => c.Products).HasForeignKey(x => x.CategoryId);
            e.HasOne(x => x.Brand).WithMany().HasForeignKey(x => x.BrandId);
            e.HasOne(x => x.Inventory).WithOne(i => i.Product).HasForeignKey<InventoryItem>(i => i.ProductId);
        });

        mb.Entity<InventoryItem>(e =>
        {
            e.ToTable("inventory");
            e.HasKey(x => x.ProductId);
            e.Property(x => x.UpdatedAt).HasDefaultValueSql("CURRENT_TIMESTAMP");
        });

        mb.Entity<ProductImage>(e =>
        {
            e.ToTable("product_images");
            e.HasKey(x => x.ProductId);
            e.Property(x => x.UploadedAt).HasDefaultValueSql("CURRENT_TIMESTAMP");
        });

        mb.Entity<CartItem>(e =>
        {
            e.ToTable("cart_items");
            e.HasKey(x => new { x.UserId, x.ProductId });
            e.Property(x => x.AddedAt).HasDefaultValueSql("CURRENT_TIMESTAMP");
            e.HasOne(x => x.Product).WithMany().HasForeignKey(x => x.ProductId);
        });

        mb.Entity<Order>(e =>
        {
            e.ToTable("orders");
            e.HasKey(x => x.OrderId);
            e.HasOne(x => x.User).WithMany(u => u.Orders).HasForeignKey(x => x.UserId);
            e.HasOne(x => x.Address).WithMany().HasForeignKey(x => x.AddressId);
            e.HasOne(x => x.Payment).WithOne().HasForeignKey<Payment>(p => p.OrderId);
            e.HasOne(x => x.Shipment).WithOne().HasForeignKey<Shipment>(s => s.OrderId);
        });

        mb.Entity<OrderItem>(e =>
        {
            e.ToTable("order_items");
            e.HasKey(x => new { x.OrderId, x.ProductId });
            e.HasOne(x => x.Order).WithMany(o => o.Items).HasForeignKey(x => x.OrderId);
            e.HasOne(x => x.Product).WithMany().HasForeignKey(x => x.ProductId);
        });

        mb.Entity<Payment>(e =>
        {
            e.ToTable("payments");
            e.HasKey(x => x.PaymentId);
        });

        mb.Entity<Shipment>(e =>
        {
            e.ToTable("shipments");
            e.HasKey(x => x.ShipmentId);
        });

        mb.Entity<Review>(e =>
        {
            e.ToTable("reviews");
            e.HasKey(x => x.ReviewId);
            e.Property(x => x.CreatedAt).HasDefaultValueSql("CURRENT_TIMESTAMP");
            e.HasOne(x => x.User).WithMany().HasForeignKey(x => x.UserId);
        });

        mb.Entity<PriceHistory>(e =>
        {
            e.ToTable("price_history");
            e.HasKey(x => x.HistoryId);
        });

        // Представлення каталогу: лише читання
        mb.Entity<CatalogItem>(e =>
        {
            e.HasNoKey();
            e.ToView("v_catalog");
        });
    }
}
