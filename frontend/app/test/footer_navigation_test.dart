import 'package:flutter_test/flutter_test.dart';
import 'package:siao/data/models.dart';

void main() {
  const base = AppUser(
    id: 'u1',
    email: 'u@example.com',
    role: 'friends',
    access: [],
  );

  test('default footer follows SUD visibility', () {
    expect(resolveFooterItems(base), ['sud', 'memorias', 'localizacao', 'perfil']);
    expect(
      resolveFooterItems(
        const AppUser(
          id: 'u1',
          email: 'u@example.com',
          role: 'friends',
          access: [],
          hideChurchContent: true,
        ),
      ),
      ['chat', 'memorias', 'localizacao', 'perfil'],
    );
  });

  test('custom footer can replace SUD with Notas and keeps Perfil', () {
    const user = AppUser(
      id: 'u1',
      email: 'u@example.com',
      role: 'friends',
      access: [],
      footerItems: ['notas', 'memorias', 'localizacao'],
    );
    expect(
      resolveFooterItems(user),
      ['notas', 'memorias', 'localizacao', 'perfil'],
    );
  });

  test('custom footer respects hidden church content and max 3 shortcuts', () {
    const user = AppUser(
      id: 'u1',
      email: 'u@example.com',
      role: 'friends',
      access: [],
      hideChurchContent: true,
      footerItems: ['sud', 'chat', 'notas', 'memorias', 'localizacao'],
    );
    expect(
      resolveFooterItems(user),
      ['chat', 'notas', 'memorias', 'perfil'],
    );
  });

  test('AppUser parses navigation preferences', () {
    final user = AppUser.fromJson({
      'id': 'u1',
      'email': 'u@example.com',
      'role': 'friends',
      'access': [],
      'footerItems': ['notas', 'perfil'],
      'showNotifications': false,
      'showChatIcon': false,
    });
    expect(user.footerItems, ['notas', 'perfil']);
    expect(user.showNotifications, isFalse);
    expect(user.showChatIcon, isFalse);
  });
}
