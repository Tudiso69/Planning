import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  // Toggle entre Appels et Schedules
  bool _showCalls = true; // true = Appels, false = Schedules

  // Appels
  List _calls = [];
  bool _isLoadingCalls = false;
  String _callPeriod = 'all';
  String _callType = 'all';

  // Schedules
  List _schedules = [];
  bool _isLoadingSchedules = false;
  String _schedulePeriod = 'all';

  @override
  void initState() {
    super.initState();
    _loadCallsHistory();
    _loadSchedulesHistory();
  }

  Future<void> _loadCallsHistory() async {
    setState(() => _isLoadingCalls = true);
    final result = await ApiService.getCallsHistory(
      period: _callPeriod,
      type: _callType,
    );
    setState(() => _isLoadingCalls = false);

    if (result['success']) {
      setState(() => _calls = result['calls'] ?? []);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message']),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadSchedulesHistory() async {
    setState(() => _isLoadingSchedules = true);
    final result = await ApiService.getSchedulesHistory(period: _schedulePeriod);
    setState(() => _isLoadingSchedules = false);

    if (result['success']) {
      setState(() => _schedules = result['history'] ?? []);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message']),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _refreshCurrent() async {
    if (_showCalls) {
      await _loadCallsHistory();
    } else {
      await _loadSchedulesHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          // En-tête avec switch
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _showCalls = true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _showCalls ? Colors.cyan.shade600 : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.phone,
                            color: _showCalls ? Colors.white : Colors.grey.shade600,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Appels',
                            style: TextStyle(
                              color: _showCalls ? Colors.white : Colors.grey.shade600,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _showCalls = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: !_showCalls ? Colors.green.shade600 : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.event_available,
                            color: !_showCalls ? Colors.white : Colors.grey.shade600,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Horaires',
                            style: TextStyle(
                              color: !_showCalls ? Colors.white : Colors.grey.shade600,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Contenu
          Expanded(
            child: _showCalls ? _buildCallsView() : _buildSchedulesView(),
          ),
        ],
      ),
    );
  }

  // ============================================
  // VUE APPELS
  // ============================================
  Widget _buildCallsView() {
    return Column(
      children: [
        // Filtres
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.white,
          child: Row(
            children: [
              Expanded(
                child: _buildFilterChip(
                  label: 'Période',
                  value: _callPeriod,
                  options: {
                    'all': 'Tout',
                    'today': 'Récent',
                    'week': 'Semaine',
                    'month': 'Mois',
                  },
                  onChanged: (value) {
                    setState(() => _callPeriod = value);
                    _loadCallsHistory();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildFilterChip(
                  label: 'Type',
                  value: _callType,
                  options: {
                    'all': 'Tous',
                    'incoming': 'Entrants',
                    'outgoing': 'Sortants',
                  },
                  onChanged: (value) {
                    setState(() => _callType = value);
                    _loadCallsHistory();
                  },
                ),
              ),
            ],
          ),
        ),

        // Liste
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadCallsHistory,
            child: _isLoadingCalls
                ? const Center(child: CircularProgressIndicator())
                : _calls.isEmpty
                ? _buildEmptyState(
              icon: Icons.phone_disabled,
              message: 'Aucun appel dans l\'historique',
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _calls.length,
              itemBuilder: (context, index) {
                return _buildCallCard(_calls[index]);
              },
            ),
          ),
        ),
      ],
    );
  }

  // ============================================
  // VUE SCHEDULES
  // ============================================
  Widget _buildSchedulesView() {
    return Column(
      children: [
        // Filtre
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.white,
          child: _buildFilterChip(
            label: 'Période',
            value: _schedulePeriod,
            options: {
              'all': 'Tout',
              'today': 'Récent',
              'week': 'Semaine',
              'month': 'Mois',
            },
            onChanged: (value) {
              setState(() => _schedulePeriod = value);
              _loadSchedulesHistory();
            },
          ),
        ),

        // Liste
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadSchedulesHistory,
            child: _isLoadingSchedules
                ? const Center(child: CircularProgressIndicator())
                : _schedules.isEmpty
                ? _buildEmptyState(
              icon: Icons.event_busy,
              message: 'Aucun horaire complété',
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _schedules.length,
              itemBuilder: (context, index) {
                return _buildScheduleCard(_schedules[index]);
              },
            ),
          ),
        ),
      ],
    );
  }

  // ============================================
  // WIDGETS
  // ============================================

  Widget _buildFilterChip({
    required String label,
    required String value,
    required Map<String, String> options,
    required Function(String) onChanged,
  }) {
    return PopupMenuButton<String>(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.cyan.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.cyan.shade200),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$label: ${options[value]}',
              style: TextStyle(
                color: Colors.cyan.shade900,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            Icon(Icons.arrow_drop_down, color: Colors.cyan.shade700),
          ],
        ),
      ),
      itemBuilder: (context) => options.entries
          .map((entry) => PopupMenuItem(
        value: entry.key,
        child: Text(entry.value),
      ))
          .toList(),
      onSelected: onChanged,
    );
  }

  Widget _buildEmptyState({required IconData icon, required String message}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCallCard(dynamic call) {
    final isIncoming = call['call_direction'] == 'incoming';
    final dateTime = DateTime.parse(call['created_at']);
    final formattedDate = DateFormat('dd/MM/yyyy HH:mm').format(dateTime);
    final duration = call['duration_seconds'] ?? 0;
    final durationText = _formatDuration(duration);

    final contactName = isIncoming
        ? '${call['caller_nom']} ${call['caller_prenom'] ?? ''}'.trim()
        : '${call['receiver_nom']} ${call['receiver_prenom'] ?? ''}'.trim();

    final contactNumber = isIncoming ? call['caller_numero'] : call['receiver_numero'];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isIncoming ? Colors.green.shade50 : Colors.blue.shade50,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isIncoming ? Icons.call_received : Icons.call_made,
            color: isIncoming ? Colors.green.shade700 : Colors.blue.shade700,
          ),
        ),
        title: Text(
          contactName,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(contactNumber),
            const SizedBox(height: 4),
            Text(
              formattedDate,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _getStatusColor(call['call_status']).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _getStatusText(call['call_status']),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _getStatusColor(call['call_status']),
                ),
              ),
            ),
            if (duration > 0) ...[
              const SizedBox(height: 4),
              Text(
                durationText,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleCard(dynamic schedule) {
    final dateDebut = DateTime.parse(schedule['date_debut']);
    final dateFin = DateTime.parse(schedule['date_fin']);
    final archivedAt = DateTime.parse(schedule['archived_at']);

    final formattedDateDebut = DateFormat('dd/MM/yyyy').format(dateDebut);
    final formattedDateFin = DateFormat('dd/MM/yyyy').format(dateFin);
    final formattedArchived = DateFormat('dd/MM HH:mm').format(archivedAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // En-tête
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.check_circle,
                    color: Colors.green.shade700,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        schedule['titre'],
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Par ${schedule['createur_nom']} ${schedule['createur_prenom'] ?? ''}'.trim(),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Dates et heures
            Row(
              children: [
                Icon(Icons.calendar_today, size: 16, color: Colors.cyan.shade600),
                const SizedBox(width: 8),
                Text(
                  formattedDateDebut == formattedDateFin
                      ? formattedDateDebut
                      : '$formattedDateDebut - $formattedDateFin',
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.access_time, size: 16, color: Colors.cyan.shade600),
                const SizedBox(width: 8),
                Text(
                  '${schedule['heure_debut']} - ${schedule['heure_fin']}',
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),

            if (schedule['lieu'] != null && schedule['lieu'].isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.location_on, size: 16, color: Colors.orange.shade600),
                  const SizedBox(width: 8),
                  Text(
                    schedule['lieu'],
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ],

            if (schedule['participants_count'] != null && schedule['participants_count'] > 0) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.people, size: 16, color: Colors.purple.shade600),
                  const SizedBox(width: 8),
                  Text(
                    '${schedule['participants_count']} participant(s)',
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 12),

            // Date archivage
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.archive, size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 6),
                  Text(
                    'Archivé le $formattedArchived',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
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

  String _formatDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return remainingSeconds > 0 ? '${minutes}min ${remainingSeconds}s' : '${minutes}min';
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed':
        return Colors.green;
      case 'missed':
        return Colors.red;
      case 'rejected':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'completed':
        return 'Complété';
      case 'missed':
        return 'Manqué';
      case 'rejected':
        return 'Refusé';
      default:
        return status;
    }
  }
}
