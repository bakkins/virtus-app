import 'package:flutter/material.dart';

class ProfileSetupBanner extends StatelessWidget {
  const ProfileSetupBanner({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const Key('profile-setup-banner'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.person_outline),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Choose a username so friends can find and add you.',
                  ),
                ),
                TextButton(onPressed: onTap, child: const Text('Set up')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
