import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/blueprint_background.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_card.dart';
import '../../main/main_screen.dart';
import '../../onboarding/providers/onboarding_provider.dart';
import '../../recurring/providers/recurring_provider.dart';
import '../../transactions/providers/transaction_provider.dart';
import '../widgets/category_pie_chart.dart';
import '../widgets/expense_bar_chart.dart';
import '../widgets/recent_transactions_list.dart';
import '../widgets/saving_goals_preview_card.dart';
import '../widgets/spending_anomaly_banner.dart';
import '../widgets/summary_cards.dart';
import '../widgets/widget_2x2.dart';
import '../../settings/providers/settings_provider.dart';

/// Layar utama Dashboard keuangan SmartFi
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final dailyAnomaly = ref.watch(dailyAnomalyProvider);

    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);

    return BlueprintBackground(
      child: RefreshIndicator(
        color: NeoColors.primaryBlue,
        backgroundColor: NeoColors.surface(context),
        onRefresh: () async {
          await ref.read(transactionsProvider.notifier).loadTransactions(showLoading: false);
        },
        child: transactionsAsync.when(
          loading: () => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.65,
                child: Center(
                  child: CircularProgressIndicator(color: textCol),
                ),
              ),
            ],
          ),
          error: (err, _) => ListView(
            padding: const EdgeInsets.all(24),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(height: MediaQuery.of(context).size.height * 0.2),
              Icon(Icons.cloud_off, size: 48, color: mutedCol),
              const SizedBox(height: 12),
              Text(
                'Gagal memuat data dashboard.\nTarik ke bawah atau tekan Coba Lagi.\n($err)',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, color: textCol),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => ref.read(transactionsProvider.notifier).loadTransactions(),
                icon: const Icon(Icons.refresh),
                label: const Text('COBA LAGI'),
              ),
            ],
          ),
          data: (transactions) {
            final tutorialKeys = ref.read(tutorialKeysProvider);

            // Perhitungan data keuangan
            final income = transactions
                .where((t) => t.isIncome)
                .fold<int>(0, (sum, t) => sum + t.nominal);
            final expense = transactions
                .where((t) => t.isExpense)
                .fold<int>(0, (sum, t) => sum + t.nominal);
            final balance = income - expense;

            final now = DateTime.now();
            final transactionsThisMonth = transactions
                .where((t) =>
                    t.transactionDate.month == now.month &&
                    t.transactionDate.year == now.year)
                .toList();

            final incomeThisMonth = transactionsThisMonth
                .where((t) => t.isIncome)
                .fold<int>(0, (sum, t) => sum + t.nominal);
            final expenseThisMonth = transactionsThisMonth
                .where((t) => t.isExpense)
                .fold<int>(0, (sum, t) => sum + t.nominal);

            return ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                // Header Sambutan
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DASHBOARD UTAMA',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                              color: textCol,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'RINGKASAN FINANSIAL ANDA',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: mutedCol,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: NeoColors.yellowAccent,
                        border: Border.all(color: NeoColors.black, width: 2),
                        boxShadow: NeoColors.hardShadow(offset: 2),
                      ),
                      child: const Text(
                        'AKTIF',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: NeoColors.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Banner Peringatan Anomali Pengeluaran Harian (jika terdeteksi)
                if (dailyAnomaly.isAnomaly) ...[
                  SpendingAnomalyBanner(
                    anomaly: dailyAnomaly,
                    onAskMentor: () {
                      ref.read(mainTabIndexProvider.notifier).state = 2;
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                // 3 Kartu Ringkasan (Saldo, Masuk, Keluar)
                DashboardSummaryCards(
                  key: tutorialKeys.dashboardSummaryKey,
                  balance: balance,
                  income: income,
                  expense: expense,
                ),
                const SizedBox(height: 20),

                // Widget 2x2 Doughnut Metrics
                Widget2x2(
                  balance: balance,
                  incomeThisMonth: incomeThisMonth,
                  expenseThisMonth: expenseThisMonth,
                  targetSavings: ref.watch(settingsProvider).savingsTarget,
                  transactionsThisMonth: transactionsThisMonth,
                ),
                const SizedBox(height: 20),

                // Pengingat Tagihan / Transaksi Rutin Jatuh Tempo (Point 5)
                Builder(
                  builder: (context) {
                    final dueRules = ref.watch(dueRecurringProvider);
                    if (dueRules.isEmpty) return const SizedBox.shrink();
                    final first = dueRules.first;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: NeoCard(
                        backgroundColor: NeoColors.yellowAccent,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.event_repeat,
                                  size: 20,
                                  color: NeoColors.black,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${dueRules.length} JADWAL RUTIN JATUH TEMPO',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                      color: NeoColors.black,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${first.title} (${CurrencyFormatter.formatRupiah(first.nominal)})${dueRules.length > 1 ? ' +${dueRules.length - 1} lainnya' : ''} siap dicatat.',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: NeoColors.black,
                              ),
                            ),
                            const SizedBox(height: 10),
                            NeoButton(
                              text: 'KELOLA & CATAT TAGIHAN',
                              variant: NeoButtonVariant.primary,
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 14,
                              ),
                              onPressed: () => context.push('/recurring'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                // Ringkasan Target Menabung Bertujuan (Point 7)
                const SavingGoalsPreviewCard(),
                const SizedBox(height: 20),

                // Grafik Batang Pengeluaran 7 Hari
                ExpenseBarChart(
                  transactions: transactions,
                ),
                const SizedBox(height: 20),

                // Diagram Pie Distribusi Kategori
                CategoryPieChart(
                  transactions: transactions,
                ),
                const SizedBox(height: 20),

                // 5 Transaksi Terbaru
                RecentTransactionsList(
                  transactions: transactions,
                ),
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }
}
