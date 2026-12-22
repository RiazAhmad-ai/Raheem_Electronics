import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../domain/models/audit_log_entry.dart';
import '../../domain/models/product.dart';
import '../../domain/models/sale_receipt.dart';
import '../../domain/models/shop_expense.dart';
import '../../domain/models/stock_purchase.dart';
import '../../services/csv_export_service.dart';
import '../../state/shop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/security_pin_dialog.dart';

enum _AnalyticsTab { overview, expenses, closing, audit }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.controller});

  final ShopController controller;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  _AnalyticsTab _tab = _AnalyticsTab.overview;
  String _auditCategory = 'all';
  final TextEditingController _actualCashController = TextEditingController();
  final TextEditingController _closingNoteController = TextEditingController();
  final TextEditingController _expenseTitleController = TextEditingController();
  final TextEditingController _expenseAmountController =
      TextEditingController();
  final TextEditingController _expenseNotesController = TextEditingController();
  String _expenseCategory = 'General';
  bool _isSavingClosing = false;
  bool _isSavingExpense = false;

  @override
  void dispose() {
    _actualCashController.dispose();
    _closingNoteController.dispose();
    _expenseTitleController.dispose();
    _expenseAmountController.dispose();
    _expenseNotesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final products = controller.allProducts;
    final receipts = controller.allReceipts;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(const Duration(days: 6));
    final monthStart = DateTime(now.year, now.month, 1);
    final yearStart = DateTime(now.year, 1, 1);

    // Inventory valuation
    double totalWholesaleValue = 0;
    double totalRetailValue = 0;
    int totalStockUnits = 0;
    int lowStockCount = 0;
    int outOfStockCount = 0;
    int missingWholesaleCount = 0;

    for (final p in products) {
      if (p.quantity > 0) {
        totalWholesaleValue += p.quantity * p.wholesalePrice;
        totalRetailValue += p.quantity * p.sellingPrice;
        totalStockUnits += p.quantity;
        if (p.wholesalePrice <= 0) {
          missingWholesaleCount++;
        }
      }
      if (p.quantity <= 0) {
        outOfStockCount++;
      } else if (p.quantity <= 5) {
        lowStockCount++;
      }
    }

    final estimatedMargin = totalRetailValue - totalWholesaleValue;
    final marginPct = totalWholesaleValue > 0
        ? ((estimatedMargin / totalWholesaleValue) * 100)
        : 0.0;

    // Sales periods
    final todaySales = _summarizeReceipts(
      receipts.where((r) => !r.createdAt.isBefore(todayStart)),
    );
    final weekSales = _summarizeReceipts(
      receipts.where((r) => !r.createdAt.isBefore(weekStart)),
    );
    final monthSales = _summarizeReceipts(
      receipts.where((r) => !r.createdAt.isBefore(monthStart)),
    );
    final yearSales = _summarizeReceipts(
      receipts.where((r) => !r.createdAt.isBefore(yearStart)),
    );
    final allTimeSales = _summarizeReceipts(receipts);

    double cashTotal = 0;
    double khataTotal = 0;
    for (final r in receipts) {
      if (r.isKhata) {
        khataTotal += r.totalAmount;
      } else {
        cashTotal += r.totalAmount;
      }
    }

    // Last 7 days daily breakdown
    final dailyBars =
        <({String label, String shortLabel, double total, int bills, bool isToday})>[];
    double maxDayTotal = 0;
    for (int offset = 6; offset >= 0; offset--) {
      final day = todayStart.subtract(Duration(days: offset));
      final nextDay = day.add(const Duration(days: 1));
      final dayReceipts = receipts.where(
        (r) => !r.createdAt.isBefore(day) && r.createdAt.isBefore(nextDay),
      );
      final summary = _summarizeReceipts(dayReceipts);
      if (summary.total > maxDayTotal) maxDayTotal = summary.total;
      final label = offset == 0
          ? 'Today'
          : (offset == 1 ? 'Yesterday' : '${day.day}/${day.month}');
      final shortLabel = offset == 0 ? 'Today' : '${day.day}/${day.month}';
      dailyBars.add((
        label: label,
        shortLabel: shortLabel,
        total: summary.total,
        bills: summary.bills,
        isToday: offset == 0,
      ));
    }

    return Column(
      children: [
        _buildHeader(products.length, receipts.length),
        Expanded(
          child: switch (_tab) {
            _AnalyticsTab.overview => SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroBanner(
                      totalRetailValue: totalRetailValue,
                      totalWholesaleValue: totalWholesaleValue,
                      estimatedMargin: estimatedMargin,
                      marginPct: marginPct,
                      todayTotal: todaySales.total,
                      todayBills: todaySales.bills,
                      khataReceivable: controller.totalKhataReceivable,
                    ),
                    const SizedBox(height: 24),
                    const _SectionHeading(
                      icon: Icons.inventory_2_rounded,
                      title: 'Inventory Valuation',
                      subtitle: 'Total value of all products currently in stock',
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 900
                            ? 4
                            : (constraints.maxWidth >= 540 ? 2 : 1);
                        final cardWidth =
                            (constraints.maxWidth - (cols - 1) * 14) / cols;
                        return Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          children: [
                            SizedBox(
                              width: cardWidth,
                              child: _AnalyticsStatCard(
                                title: 'Total Stock (Wholesale)',
                                value: formatCurrency(totalWholesaleValue),
                                subtitle: missingWholesaleCount > 0
                                    ? '$missingWholesaleCount items ki wholesale price 0 hai'
                                    : 'Wholesale rate par kul qeemat',
                                icon: Icons.warehouse_rounded,
                                color: const Color(0xFF0F766E),
                                bgColor: const Color(0xFFCCFBF1),
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _AnalyticsStatCard(
                                title: 'Total Stock (Retail)',
                                value: formatCurrency(totalRetailValue),
                                subtitle: 'Retail rate par kul qeemat',
                                icon: Icons.storefront_rounded,
                                color: const Color(0xFF0369A1),
                                bgColor: const Color(0xFFE0F2FE),
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _AnalyticsStatCard(
                                title: 'Expected Margin',
                                value: formatCurrency(estimatedMargin),
                                subtitle: totalWholesaleValue > 0
                                    ? '+${marginPct.toStringAsFixed(1)}% markup on wholesale'
                                    : 'Retail minus Wholesale farq',
                                icon: Icons.trending_up_rounded,
                                color: const Color(0xFF15803D),
                                bgColor: const Color(0xFFDCFCE7),
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _AnalyticsStatCard(
                                title: 'Stock Units',
                                value: '$totalStockUnits pcs',
                                subtitle:
                                    '${products.length} items • $lowStockCount low • $outOfStockCount out',
                                icon: Icons.layers_rounded,
                                color: const Color(0xFF4338CA),
                                bgColor: const Color(0xFFE0E7FF),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 26),
                    const _SectionHeading(
                      icon: Icons.bar_chart_rounded,
                      title: 'Sales Summary (Daily / Weekly / Monthly / Yearly)',
                      subtitle: 'Total sales revenue and bill counts for each period',
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 900
                            ? 4
                            : (constraints.maxWidth >= 540 ? 2 : 1);
                        final cardWidth =
                            (constraints.maxWidth - (cols - 1) * 14) / cols;
                        return Wrap(
                          spacing: 14,
                          runSpacing: 14,
                          children: [
                            SizedBox(
                              width: cardWidth,
                              child: _AnalyticsStatCard(
                                title: 'Daily Sale (Today)',
                                value: formatCurrency(todaySales.total),
                                subtitle:
                                    '${todaySales.bills} bills • ${todaySales.units} pcs',
                                icon: Icons.today_rounded,
                                color: const Color(0xFF0284C7),
                                bgColor: const Color(0xFFE0F2FE),
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _AnalyticsStatCard(
                                title: 'Weekly Sale (7 Days)',
                                value: formatCurrency(weekSales.total),
                                subtitle:
                                    '${weekSales.bills} bills • ${weekSales.units} pcs',
                                icon: Icons.date_range_rounded,
                                color: const Color(0xFF7C3AED),
                                bgColor: const Color(0xFFEDE9FE),
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _AnalyticsStatCard(
                                title: 'Monthly Sale',
                                value: formatCurrency(monthSales.total),
                                subtitle:
                                    '${monthSales.bills} bills • ${monthSales.units} pcs',
                                icon: Icons.calendar_month_rounded,
                                color: const Color(0xFFB45309),
                                bgColor: const Color(0xFFFEF3C7),
                              ),
                            ),
                            SizedBox(
                              width: cardWidth,
                              child: _AnalyticsStatCard(
                                title: 'Yearly Sale (${now.year})',
                                value: formatCurrency(yearSales.total),
                                subtitle:
                                    '${yearSales.bills} bills • ${yearSales.units} pcs',
                                icon: Icons.event_available_rounded,
                                color: const Color(0xFF15803D),
                                bgColor: const Color(0xFFDCFCE7),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 820;
                        final breakdownCard = _buildWeeklyChartCard(
                          dailyBars: dailyBars,
                          maxDayTotal: maxDayTotal,
                          weekTotal: weekSales.total,
                        );

                        final summaryCard = _buildSummaryCard(
                          allTimeTotal: allTimeSales.total,
                          cashTotal: cashTotal,
                          khataTotal: khataTotal,
                          khataReceivable: controller.totalKhataReceivable,
                          totalBills: allTimeSales.bills,
                          totalUnits: allTimeSales.units,
                        );

                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 3, child: breakdownCard),
                              const SizedBox(width: 16),
                              Expanded(flex: 2, child: summaryCard),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            breakdownCard,
                            const SizedBox(height: 14),
                            summaryCard,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 22),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 820;
                        final topSellersCard = _buildTopSellersCard(receipts);
                        final restockCard = _buildRestockListCard(products);
                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: topSellersCard),
                              const SizedBox(width: 16),
                              Expanded(child: restockCard),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            topSellersCard,
                            const SizedBox(height: 14),
                            restockCard,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            _AnalyticsTab.expenses => _buildExpensesAndProfitView(
                todayStart,
                monthStart,
                receipts,
                controller.allExpenses,
              ),
            _AnalyticsTab.closing => _buildDayClosingView(todayStart, receipts),
            _AnalyticsTab.audit => _buildAuditLogView(),
          },
        ),
      ],
    );
  }

  Widget _buildTopSellersCard(List<SaleReceipt> receipts) {
    final byProduct = <String, ({int qty, double revenue})>{};
    for (final r in receipts) {
      for (final line in r.items) {
        final netQty = line.netSoldQuantity;
        if (netQty <= 0) continue;
        final prev = byProduct[line.productName] ?? (qty: 0, revenue: 0.0);
        byProduct[line.productName] = (
          qty: prev.qty + netQty,
          revenue: prev.revenue + (line.unitPrice * netQty),
        );
      }
    }
    final ranked = byProduct.entries.toList()
      ..sort((a, b) => b.value.qty.compareTo(a.value.qty));
    final top = ranked.take(10).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.emoji_events_outlined,
                    size: 19, color: AppTheme.warning),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Top-Selling Products',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (top.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No sales data yet to rank top products.',
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
              )
            else
              for (int i = 0; i < top.length; i++) ...[
                if (i > 0) const Divider(height: 12),
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i < 3
                            ? AppTheme.primaryLight
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: i < 3
                              ? AppTheme.primary
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        top[i].key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${top[i].value.qty} sold',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      formatCurrency(top[i].value.revenue),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildRestockListCard(List<Product> products) {
    final lowItems = products.where((p) => p.quantity <= 5).toList()
      ..sort((a, b) => a.quantity.compareTo(b.quantity));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 19,
                  color: AppTheme.danger,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Restock Order List (${lowItems.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                if (lowItems.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final path =
                          await CsvExportService.exportRestockList(lowItems);
                      if (path != null && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Restock list exported to: $path'),
                            backgroundColor: AppTheme.primary,
                          ),
                        );
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                    ),
                    icon: const Icon(Icons.download_rounded, size: 15),
                    label: const Text('Export CSV'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (lowItems.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'All products are well stocked (> 5 pcs).',
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
              )
            else
              for (int i = 0; i < lowItems.take(10).length; i++) ...[
                if (i > 0) const Divider(height: 12),
                Builder(
                  builder: (_) {
                    final p = lowItems[i];
                    final isOut = p.quantity <= 0;
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (p.category.isNotEmpty ||
                                  p.priceCode.isNotEmpty)
                                Text(
                                  [
                                    if (p.category.isNotEmpty) p.category,
                                    if (p.priceCode.isNotEmpty) p.priceCode,
                                  ].join(' • '),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isOut
                                ? AppTheme.dangerBg
                                : const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isOut ? 'OUT OF STOCK' : '${p.quantity} left',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: isOut
                                  ? AppTheme.danger
                                  : const Color(0xFFC2410C),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
          ],
        ),
      ),
    );
  }

  double _computeGrossProfit(Iterable<SaleReceipt> receipts) {
    double profit = 0;
    for (final r in receipts) {
      double receiptGross = 0;
      bool anyCost = false;
      for (final line in r.items) {
        if (line.unitCost > 0) {
          anyCost = true;
          receiptGross += line.netProfit;
        }
      }
      if (anyCost) {
        profit += receiptGross - r.discount;
      }
    }
    return profit;
  }

  Future<void> _handleAddExpense() async {
    final title = _expenseTitleController.text.trim();
    final amount = double.tryParse(_expenseAmountController.text.trim()) ?? 0;
    if (title.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter an expense title and valid amount.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }
    setState(() => _isSavingExpense = true);
    try {
      await widget.controller.addExpense(
        title: title,
        category: _expenseCategory,
        amount: amount,
        notes: _expenseNotesController.text.trim(),
      );
      _expenseTitleController.clear();
      _expenseAmountController.clear();
      _expenseNotesController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Expense "$title" (${formatCurrency(amount)}) added.'),
          backgroundColor: AppTheme.primary,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSavingExpense = false);
    }
  }

  Widget _buildExpensesAndProfitView(
    DateTime todayStart,
    DateTime monthStart,
    List<SaleReceipt> receipts,
    List<ShopExpense> expenses,
  ) {
    final todayReceipts =
        receipts.where((r) => !r.createdAt.isBefore(todayStart));
    final monthReceipts =
        receipts.where((r) => !r.createdAt.isBefore(monthStart));

    final todayGrossProfit = _computeGrossProfit(todayReceipts);
    final monthGrossProfit = _computeGrossProfit(monthReceipts);
    final allGrossProfit = _computeGrossProfit(receipts);

    final todayExpenses = expenses
        .where((e) => !e.createdAt.isBefore(todayStart))
        .fold(0.0, (s, e) => s + e.amount);
    final monthExpenses = expenses
        .where((e) => !e.createdAt.isBefore(monthStart))
        .fold(0.0, (s, e) => s + e.amount);
    final allExpenses = expenses.fold(0.0, (s, e) => s + e.amount);

    final todayNetProfit = todayGrossProfit - todayExpenses;
    final monthNetProfit = monthGrossProfit - monthExpenses;
    final allNetProfit = allGrossProfit - allExpenses;

    const expenseCategories = [
      'General',
      'Electricity',
      'Rent',
      'Tea & Food',
      'Delivery',
      'Staff',
      'Maintenance',
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              SizedBox(
                width: 260,
                child: _AnalyticsStatCard(
                  title: "Today's Net Profit",
                  value: formatCurrency(todayNetProfit),
                  subtitle:
                      'Gross: ${formatCurrency(todayGrossProfit)}  •  Exp: ${formatCurrency(todayExpenses)}',
                  icon: Icons.trending_up_rounded,
                  color: todayNetProfit >= 0
                      ? const Color(0xFF15803D)
                      : Colors.red.shade700,
                  bgColor: todayNetProfit >= 0
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEE2E2),
                ),
              ),
              SizedBox(
                width: 260,
                child: _AnalyticsStatCard(
                  title: "This Month's Net Profit",
                  value: formatCurrency(monthNetProfit),
                  subtitle:
                      'Gross: ${formatCurrency(monthGrossProfit)}  •  Exp: ${formatCurrency(monthExpenses)}',
                  icon: Icons.calendar_month_rounded,
                  color: monthNetProfit >= 0
                      ? AppTheme.primary
                      : Colors.red.shade700,
                  bgColor: monthNetProfit >= 0
                      ? AppTheme.primaryLight
                      : const Color(0xFFFEE2E2),
                ),
              ),
              SizedBox(
                width: 260,
                child: _AnalyticsStatCard(
                  title: 'All-Time Net Profit',
                  value: formatCurrency(allNetProfit),
                  subtitle:
                      'Gross: ${formatCurrency(allGrossProfit)}  •  Exp: ${formatCurrency(allExpenses)}',
                  icon: Icons.savings_outlined,
                  color: allNetProfit >= 0
                      ? const Color(0xFF0369A1)
                      : Colors.red.shade700,
                  bgColor: allNetProfit >= 0
                      ? const Color(0xFFE0F2FE)
                      : const Color(0xFFFEE2E2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppTheme.primary.withValues(alpha: 0.25),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 18, color: AppTheme.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tip: Add "Purchase / Cost Price" on your products in Inventory to automatically track exact profit on every bill.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Record Daily Shop Expense',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    SizedBox(
                      width: 240,
                      child: TextField(
                        controller: _expenseTitleController,
                        decoration: const InputDecoration(
                          labelText: 'Expense Title *',
                          hintText: 'e.g. Electricity Bill, Tea',
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<String>(
                        initialValue: _expenseCategory,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          isDense: true,
                        ),
                        items: expenseCategories
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _expenseCategory = v);
                        },
                      ),
                    ),
                    SizedBox(
                      width: 160,
                      child: TextField(
                        controller: _expenseAmountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Amount *',
                          prefixText: 'Rs. ',
                          isDense: true,
                        ),
                        onSubmitted: (_) => _handleAddExpense(),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _expenseNotesController,
                        decoration: const InputDecoration(
                          labelText: 'Notes (Optional)',
                          isDense: true,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _isSavingExpense ? null : _handleAddExpense,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(_isSavingExpense ? 'Saving...' : 'Add Expense'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                  child: Row(
                    children: [
                      Text(
                        'Expense History (${expenses.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (expenses.isNotEmpty) ...[
                        OutlinedButton.icon(
                          onPressed: () async {
                            final path =
                                await CsvExportService.exportExpenses(expenses);
                            if (path != null && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Expenses exported to: $path'),
                                  backgroundColor: AppTheme.primary,
                                ),
                              );
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                          ),
                          icon: const Icon(Icons.download_rounded, size: 15),
                          label: const Text('Export CSV'),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Text(
                        'Total: ${formatCurrency(allExpenses)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppTheme.borderSubtle),
                if (expenses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(
                      child: Text(
                        'No shop expenses recorded yet.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: expenses.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: AppTheme.borderSubtle),
                    itemBuilder: (context, index) {
                      final exp = expenses[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFFEF2F2),
                          child: Icon(
                            Icons.receipt_outlined,
                            size: 18,
                            color: Colors.red.shade700,
                          ),
                        ),
                        title: Text(
                          exp.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          [
                            exp.category,
                            formatDateTime(exp.createdAt),
                            if (exp.notes.isNotEmpty) exp.notes,
                          ].join(' • '),
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '- ${formatCurrency(exp.amount)}',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.red.shade700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Delete expense',
                              onPressed: exp.id == null
                                  ? null
                                  : () => widget.controller
                                      .deleteExpense(exp.id!),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                                color: Colors.redAccent,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildStockPurchasesHistoryCard(widget.controller.allStockPurchases),
        ],
      ),
    );
  }

  Widget _buildStockPurchasesHistoryCard(List<StockPurchase> purchases) {
    final totalPurchaseCost =
        purchases.fold(0.0, (sum, item) => sum + item.totalCost);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            child: Row(
              children: [
                Text(
                  'Supplier Stock-In / Purchase History (${purchases.length})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  'Total: ${formatCurrency(totalPurchaseCost)}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppTheme.borderSubtle),
          if (purchases.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No supplier stock-in entries yet. Use the Stock-In icon on any product in Inventory.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: purchases.take(25).length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AppTheme.borderSubtle),
              itemBuilder: (context, index) {
                final sp = purchases[index];
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.successBg,
                    child: Icon(
                      Icons.move_to_inbox_rounded,
                      size: 18,
                      color: AppTheme.success,
                    ),
                  ),
                  title: Text(
                    '${sp.productName} (+${sp.quantity} pcs)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    [
                      if (sp.supplierName.isNotEmpty) sp.supplierName,
                      if (sp.unitCost > 0)
                        '@ ${formatCurrency(sp.unitCost)} / unit',
                      formatDateTime(sp.createdAt),
                      if (sp.notes.isNotEmpty) sp.notes,
                    ].join(' • '),
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: sp.totalCost > 0
                      ? Text(
                          formatCurrency(sp.totalCost),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        )
                      : null,
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildHeroBanner({
    required double totalRetailValue,
    required double totalWholesaleValue,
    required double estimatedMargin,
    required double marginPct,
    required double todayTotal,
    required int todayBills,
    required double khataReceivable,
  }) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF134E4A)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 680;
          final leftBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2DD4BF).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF2DD4BF).withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Text(
                      'LIVE BUSINESS OVERVIEW',
                      style: TextStyle(
                        color: Color(0xFF5EEAD4),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Total Stock (Retail Valuation)',
                style: TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                formatCurrency(totalRetailValue),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: [
                  _HeroPill(
                    label: 'Wholesale: ${formatCurrency(totalWholesaleValue)}',
                  ),
                  _HeroPill(
                    label: totalWholesaleValue > 0
                        ? 'Margin: ${formatCurrency(estimatedMargin)} (+${marginPct.toStringAsFixed(1)}%)'
                        : 'Margin: ${formatCurrency(estimatedMargin)}',
                    accent: const Color(0xFF4ADE80),
                  ),
                ],
              ),
            ],
          );

          final rightBlock = Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _HeroMiniBox(
                label: "Today's Sale",
                value: formatCurrency(todayTotal),
                sub: '$todayBills bill(s)',
                color: const Color(0xFF38BDF8),
              ),
              _HeroMiniBox(
                label: 'Credit Receivable',
                value: formatCurrency(khataReceivable),
                sub: 'Total receivable',
                color: const Color(0xFFFBBF24),
              ),
            ],
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                leftBlock,
                const SizedBox(height: 16),
                rightBlock,
              ],
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: leftBlock),
              const SizedBox(width: 20),
              rightBlock,
            ],
          );
        },
      ),
    );
  }

  Widget _buildWeeklyChartCard({
    required List<
      ({String label, String shortLabel, double total, int bills, bool isToday})
    >
    dailyBars,
    required double maxDayTotal,
    required double weekTotal,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Last 7 Days Sales Trend',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Rozana bikri ka graph',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '7D: ${formatCurrency(weekTotal)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 165,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: dailyBars.map((day) {
                  final ratio = maxDayTotal > 0
                      ? (day.total / maxDayTotal).clamp(0.0, 1.0)
                      : 0.0;
                  final barHeight = day.total > 0 ? (10 + ratio * 98) : 6.0;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Tooltip(
                        message:
                            '${day.label}: ${formatCurrency(day.total)} (${day.bills} bills)',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              day.total > 0
                                  ? _compactAmount(day.total)
                                  : '0',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: day.isToday
                                    ? AppTheme.primary
                                    : AppTheme.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: barHeight,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: day.isToday
                                      ? const [
                                          Color(0xFF0F766E),
                                          Color(0xFF2DD4BF),
                                        ]
                                      : (day.total > 0
                                            ? const [
                                                Color(0xFF334155),
                                                Color(0xFF64748B),
                                              ]
                                            : const [
                                                Color(0xFFE2E8F0),
                                                Color(0xFFE2E8F0),
                                              ]),
                                ),
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              day.shortLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: day.isToday
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: day.isToday
                                    ? AppTheme.primary
                                    : AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required double allTimeTotal,
    required double cashTotal,
    required double khataTotal,
    required double khataReceivable,
    required int totalBills,
    required int totalUnits,
  }) {
    final totalSplit = cashTotal + khataTotal;
    final cashFlex = totalSplit > 0
        ? ((cashTotal / totalSplit) * 100).round().clamp(1, 99)
        : 50;
    final khataFlex = totalSplit > 0 ? (100 - cashFlex).clamp(1, 99) : 50;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Revenue & Credit Split',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    Expanded(
                      flex: cashFlex,
                      child: Container(color: AppTheme.primary),
                    ),
                    Expanded(
                      flex: khataFlex,
                      child: Container(color: const Color(0xFFF59E0B)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            _SummaryRow(
              label: 'All-Time Revenue',
              value: formatCurrency(allTimeTotal),
              bold: true,
              valueColor: AppTheme.primary,
            ),
            _SummaryRow(
              label: 'Cash / Walk-in Sales',
              value: formatCurrency(cashTotal),
              dotColor: AppTheme.primary,
            ),
            _SummaryRow(
              label: 'Credit Sales',
              value: formatCurrency(khataTotal),
              dotColor: const Color(0xFFF59E0B),
            ),
            const Divider(height: 20),
            _SummaryRow(
              label: 'Credit Receivable (Ledger)',
              value: formatCurrency(khataReceivable),
              bold: true,
              valueColor: const Color(0xFFB91C1C),
            ),
            _SummaryRow(
              label: 'Total Bills Issued',
              value: '$totalBills',
            ),
            _SummaryRow(
              label: 'Total Units Sold',
              value: '$totalUnits pcs',
            ),
          ],
        ),
      ),
    );
  }

  String _compactAmount(double amount) {
    if (amount >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(1)}M';
    }
    if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}k';
    }
    return amount.toStringAsFixed(0);
  }

  Widget _buildHeader(int productCount, int billCount) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Analytics & Reports',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              Text(
                '$productCount products • $billCount bills • ${widget.controller.auditLogs.length} audit logs',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<_AnalyticsTab>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: _AnalyticsTab.overview,
                  icon: Icon(Icons.analytics_outlined, size: 17),
                  label: Text('Overview'),
                ),
                ButtonSegment(
                  value: _AnalyticsTab.expenses,
                  icon: Icon(Icons.account_balance_wallet_outlined, size: 17),
                  label: Text('Profit & Expenses'),
                ),
                ButtonSegment(
                  value: _AnalyticsTab.closing,
                  icon: Icon(Icons.point_of_sale_rounded, size: 17),
                  label: Text('Day Closing'),
                ),
                ButtonSegment(
                  value: _AnalyticsTab.audit,
                  icon: Icon(Icons.verified_user_outlined, size: 17),
                  label: Text('Audit Log'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (sel) => setState(() => _tab = sel.first),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayClosingView(DateTime todayStart, List<SaleReceipt> receipts) {
    double cashSales = 0;
    double creditCashPaid = 0;
    double khataSales = 0;
    int todayBills = 0;
    for (final r in receipts) {
      if (!r.createdAt.isBefore(todayStart)) {
        todayBills++;
        if (r.isKhata) {
          khataSales += r.totalAmount;
          final paidNow = r.cashReceived;
          if (paidNow != null && paidNow > 0) {
            creditCashPaid +=
                paidNow > r.totalAmount ? r.totalAmount : paidNow;
          }
        } else {
          cashSales += r.totalAmount;
        }
      }
    }
    final todayExpenses = widget.controller.allExpenses
        .where((e) => !e.createdAt.isBefore(todayStart))
        .fold(0.0, (s, e) => s + e.amount);
    final expectedCash = cashSales + creditCashPaid - todayExpenses;
    final actualCash = double.tryParse(_actualCashController.text.trim()) ?? 0;
    final hasInput = _actualCashController.text.trim().isNotEmpty;
    final diff = actualCash - expectedCash;
    final closings = widget.controller.dayClosings;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _SectionHeading(
                        icon: Icons.point_of_sale_rounded,
                        title: 'Daily Cash & Accounts Closing',
                        subtitle:
                            'Match system expected cash (Cash Sales + Credit Cash Paid - Expenses) with actual drawer cash',
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 14,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 240,
                            child: _AnalyticsStatCard(
                              title: 'Expected Cash (Today)',
                              value: formatCurrency(expectedCash),
                              subtitle:
                                  '$todayBills bill(s) today${creditCashPaid > 0 ? ' • +${formatCurrency(creditCashPaid)} credit paid' : ''}',
                              icon: Icons.payments_outlined,
                              color: AppTheme.primary,
                              bgColor: AppTheme.primaryLight,
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: _AnalyticsStatCard(
                              title: 'Credit Sales (Today)',
                              value: formatCurrency(khataSales),
                              subtitle: 'Goods sold on credit',
                              icon: Icons.menu_book_rounded,
                              color: const Color(0xFFB45309),
                              bgColor: const Color(0xFFFEF3C7),
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: _AnalyticsStatCard(
                              title: 'Shop Expenses (Today)',
                              value: formatCurrency(todayExpenses),
                              subtitle: 'Deducted from expected cash',
                              icon: Icons.money_off_csred_rounded,
                              color: Colors.red.shade700,
                              bgColor: const Color(0xFFFEE2E2),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _actualCashController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*\.?\d{0,2}'),
                                ),
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Actual Cash in Drawer (Rs.) *',
                                prefixText: 'Rs. ',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _closingNoteController,
                              decoration: const InputDecoration(
                                labelText: 'Closing Note (Optional)',
                                hintText: 'e.g. Kharch / difference reason',
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (hasInput) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: diff == 0
                                ? const Color(0xFFDCFCE7)
                                : (diff > 0
                                      ? const Color(0xFFE0F2FE)
                                      : const Color(0xFFFEE2E2)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            diff == 0
                                ? 'Exact Match! System cash aur actual cash barabar hain.'
                                : (diff > 0
                                      ? 'Cash Zyada Hai: +${formatCurrency(diff)}'
                                      : 'Cash Kam Hai (Shortage): -${formatCurrency(diff.abs())}'),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: diff == 0
                                  ? const Color(0xFF15803D)
                                  : (diff > 0
                                        ? const Color(0xFF0369A1)
                                        : const Color(0xFFB91C1C)),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: (!hasInput || _isSavingClosing)
                              ? null
                              : () async {
                                  final pinOk = await verifySecurityPin(
                                    context,
                                    widget.controller,
                                    title: 'Day Closing Verification',
                                    subtitle:
                                        'Verify PIN to record day closing.',
                                  );
                                  if (!pinOk || !mounted) return;
                                  setState(() => _isSavingClosing = true);
                                  try {
                                    await widget.controller.recordDayClosing(
                                      actualCash: actualCash,
                                      notes: _closingNoteController.text.trim(),
                                    );
                                    if (!mounted) return;
                                    _actualCashController.clear();
                                    _closingNoteController.clear();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Day Closing saved & logged in Audit Log.',
                                        ),
                                        backgroundColor: AppTheme.primary,
                                      ),
                                    );
                                  } finally {
                                    if (mounted) {
                                      setState(() => _isSavingClosing = false);
                                    }
                                  }
                                },
                          icon: const Icon(Icons.lock_clock_rounded, size: 18),
                          label: const Text('Save Day Closing'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Past Day Closings History',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (closings.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'No day closing records yet.',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  ),
                )
              else
                ...closings.map((c) {
                  final isExact = c.difference == 0;
                  final isShort = c.difference < 0;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        isExact
                            ? Icons.check_circle_rounded
                            : (isShort
                                  ? Icons.warning_amber_rounded
                                  : Icons.info_outline_rounded),
                        color: isExact
                            ? const Color(0xFF15803D)
                            : (isShort
                                  ? const Color(0xFFB91C1C)
                                  : const Color(0xFF0284C7)),
                      ),
                      title: Text(
                        '${c.closingDate} • Expected: ${formatCurrency(c.expectedCash)} • Actual: ${formatCurrency(c.actualCash)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        [
                          '${c.totalBills} bills',
                          if (c.khataSales > 0)
                            'Credit: ${formatCurrency(c.khataSales)}',
                          if (c.notes.isNotEmpty) c.notes,
                          formatDateTime(c.createdAt),
                        ].join(' • '),
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Text(
                        isExact
                            ? 'Exact'
                            : '${c.difference > 0 ? '+' : '-'}${formatCurrency(c.difference.abs())}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: isExact
                              ? const Color(0xFF15803D)
                              : (isShort
                                    ? const Color(0xFFB91C1C)
                                    : const Color(0xFF0284C7)),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAuditLogView() {
    final allLogs = widget.controller.auditLogs;
    final filtered = _auditCategory == 'all'
        ? allLogs
        : allLogs.where((l) => l.category == _auditCategory).toList();

    const categories = [
      ('all', 'All'),
      ('stock', 'Stock & Price'),
      ('khata', 'Ledger Void'),
      ('expense', 'Expenses'),
      ('return', 'Returns'),
      ('sale', 'Discounts'),
      ('closing', 'Day Closing'),
      ('security', 'Security'),
    ];

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          color: const Color(0xFFFFFBEB),
          child: Row(
            children: [
              const Icon(
                Icons.verified_user_rounded,
                color: Color(0xFFB45309),
                size: 19,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Permanent Audit Log: Every stock edit, price change, ledger void, return, discount, and reset is recorded here permanently.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: categories.map((cat) {
                final selected = _auditCategory == cat.$1;
                return ChoiceChip(
                  label: Text(cat.$2),
                  selected: selected,
                  onSelected: (_) => setState(() => _auditCategory = cat.$1),
                );
              }).toList(),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'No audit records in this category yet.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(24),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final AuditLogEntry log = filtered[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                log.category.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    log.summary,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      formatDateTime(log.createdAt),
                                      if (log.details.isNotEmpty)
                                        'Note: ${log.details}',
                                    ].join(' • '),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (log.amount != null)
                              Text(
                                formatCurrency(log.amount!.abs()),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  ({double total, int bills, int units}) _summarizeReceipts(
    Iterable<SaleReceipt> items,
  ) {
    double total = 0;
    int bills = 0;
    int units = 0;
    for (final r in items) {
      total += r.totalAmount;
      bills++;
      units += r.itemCount;
    }
    return (total: total, bills: bills, units: units);
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.label, this.accent});

  final String label;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accent ?? const Color(0xFFE2E8F0),
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _HeroMiniBox extends StatelessWidget {
  const _HeroMiniBox({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 155),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFCBD5E1),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 17.5,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppTheme.primaryLight,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: AppTheme.primary, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AnalyticsStatCard extends StatelessWidget {
  const _AnalyticsStatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bgColor,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 3, color: color),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: color, size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: color,
                          letterSpacing: -0.3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
    this.dotColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  color: bold ? AppTheme.textPrimary : AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppTheme.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
