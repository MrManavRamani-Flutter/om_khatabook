part of 'whatsapp_share_service.dart';

class _EditableShareMessageDialog extends StatefulWidget {
  final String initialEnglishText;
  final String initialHindiText;
  final String initialGujaratiText;
  final String initialSenderPhone;
  final String initialReceiverPhone;
  final String title;

  const _EditableShareMessageDialog({
    required this.initialEnglishText,
    required this.initialHindiText,
    required this.initialGujaratiText,
    required this.initialSenderPhone,
    required this.initialReceiverPhone,
    required this.title,
  });

  @override
  State<_EditableShareMessageDialog> createState() =>
      _EditableShareMessageDialogState();
}

class _EditableShareMessageDialogState
    extends State<_EditableShareMessageDialog> {
  late final TextEditingController _msgController;
  late final TextEditingController _senderController;
  late final TextEditingController _receiverController;
  String _language = 'English';
  late String _englishDraft;
  late String _hindiDraft;
  late String _gujaratiDraft;
  final Set<String> _selectedChannels = {'whatsapp'};

  @override
  void initState() {
    super.initState();
    _englishDraft = widget.initialEnglishText;
    _hindiDraft = widget.initialHindiText;
    _gujaratiDraft = widget.initialGujaratiText;
    _msgController = TextEditingController(text: _englishDraft);
    _senderController = TextEditingController(text: widget.initialSenderPhone);
    _receiverController =
        TextEditingController(text: widget.initialReceiverPhone);
  }

  @override
  void dispose() {
    _msgController.dispose();
    _senderController.dispose();
    _receiverController.dispose();
    super.dispose();
  }

  void _switchLanguage(String lang) {
    if (_language == lang) return;
    setState(() {
      if (_language == 'English') {
        _englishDraft = _msgController.text;
      } else if (_language == 'Hindi') {
        _hindiDraft = _msgController.text;
      } else {
        _gujaratiDraft = _msgController.text;
      }
      _language = lang;
      _msgController.text = lang == 'Hindi'
          ? _hindiDraft
          : (lang == 'Gujarati' ? _gujaratiDraft : _englishDraft);
    });
  }

  void _toggleChannel(String ch) {
    setState(() {
      if (_selectedChannels.contains(ch)) {
        if (_selectedChannels.length > 1) {
          _selectedChannels.remove(ch);
        }
      } else {
        _selectedChannels.add(ch);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Icon(Icons.chat_outlined, color: AppColors.cashInGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'English',
                    label: Text('English', style: TextStyle(fontSize: 11.5)),
                  ),
                  ButtonSegment(
                    value: 'Hindi',
                    label: Text('हिंदी (Hindi)', style: TextStyle(fontSize: 11.5)),
                  ),
                  ButtonSegment(
                    value: 'Gujarati',
                    label: Text('ગુજરાતી (Gujarati)', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
                selected: {_language},
                onSelectionChanged: (s) {
                  if (s.isNotEmpty) _switchLanguage(s.first);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _senderController,
                      validator: (_) => null,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        labelText: 'Sender Number (Editable)',
                        hintText: 'e.g. 98250 12345',
                        prefixIcon: const Icon(Icons.phone_forwarded, size: 16),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _receiverController,
                      validator: (_) => null,
                      style: const TextStyle(fontSize: 12.5),
                      decoration: InputDecoration(
                        labelText: 'Receiver Number (Editable)',
                        hintText: 'e.g. 98765 43210',
                        prefixIcon: const Icon(Icons.phone_in_talk, size: 16),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Select one or multiple channels:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilterChip(
                    avatar: const Icon(Icons.chat, size: 15, color: AppColors.cashInGreen),
                    label: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
                    selected: _selectedChannels.contains('whatsapp'),
                    onSelected: (_) => _toggleChannel('whatsapp'),
                  ),
                  FilterChip(
                    avatar: const Icon(Icons.send_rounded, size: 15, color: AppColors.infoBlue),
                    label: const Text('Telegram', style: TextStyle(fontSize: 12)),
                    selected: _selectedChannels.contains('telegram'),
                    onSelected: (_) => _toggleChannel('telegram'),
                  ),
                  FilterChip(
                    avatar: Icon(Icons.sms_outlined, size: 15, color: AppColors.primary),
                    label: const Text('SMS', style: TextStyle(fontSize: 12)),
                    selected: _selectedChannels.contains('sms'),
                    onSelected: (_) => _toggleChannel('sms'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _msgController,
                maxLines: 7,
                minLines: 4,
                validator: (_) => null,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
                decoration: InputDecoration(
                  labelText: 'Message Text ($_language - Editable)',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop((
            action: 'copy',
            channels: <String>{},
            text: _msgController.text,
            sender: _senderController.text,
            receiver: _receiverController.text,
            language: _language,
          )),
          icon: const Icon(Icons.copy, size: 15),
          label: const Text('Copy'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.white,
          ),
          onPressed: () => Navigator.of(context).pop((
            action: 'send',
            channels: Set<String>.from(_selectedChannels),
            text: _msgController.text,
            sender: _senderController.text,
            receiver: _receiverController.text,
            language: _language,
          )),
          icon: const Icon(Icons.send_rounded, size: 15),
          label: Text(
            _selectedChannels.length == 3
                ? 'Send All (3)'
                : 'Send (${_selectedChannels.length})',
          ),
        ),
      ],
    );
  }
}
